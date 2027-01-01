import AVFoundation
import XCTest

@testable import ScreenlyCore

final class AudioTests: XCTestCase {
    /// A synthesized PCM signal. Tests never access a microphone or a Cove grant.
    private func signal(_ seconds: Int, level: Int16) -> [Int16] {
        (0..<(seconds * 16_000)).map { $0 % 64 < 32 ? level : -level }
    }

    private func fixture(_ samples: [Int16]) throws -> URL {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        try AudioTranscriber.waveFile(samples: samples).write(to: file)
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }
        return file
    }

    func testWaveformAndRemovalsKeepSpeechHandles() async throws {
        let tone = signal(1, level: 6000)
        let file = try fixture(tone + signal(2, level: 0) + tone)
        let result = try await AudioAnalysis.analyze(url: file)
        XCTAssertEqual(result.waveform.max(), 1)
        XCTAssertEqual(result.waveform.min(), 0)
        XCTAssertEqual(result.silences.count, 1)
        let cut = try XCTUnwrap(result.silences.first)
        XCTAssertEqual(cut.start, 1.2, accuracy: 0.05)
        XCTAssertEqual(cut.end, 2.8, accuracy: 0.05)
    }

    func testAllQuietDoesNotRemoveVideoOrSendSilentAudio() async throws {
        let file = try fixture(signal(2, level: 0))
        let result = try await AudioAnalysis.analyze(url: file)
        XCTAssertTrue(result.silences.isEmpty)
        XCTAssertEqual(result.waveform.max(), 0)
        do {
            _ = try await AudioTranscriber.captions(url: file, progress: { _ in }) { _ in
                XCTFail("A silent recording should never reach a model.")
                return ""
            }
            XCTFail("Silent audio should report that no speech was found.")
        } catch AudioIssue.noSpeech {}
    }

    func testSpeechChunksRespectPausesAndDurationLimit() async throws {
        let file = try fixture(signal(1, level: 9000) + signal(2, level: 0) + signal(8, level: 3000))
        let captions = try await AudioTranscriber.captions(url: file, progress: { _ in }) { chunk in
            XCTAssertEqual(chunk.prefix(4), Data("RIFF".utf8))
            XCTAssertLessThanOrEqual(chunk.count, 44 + 6 * 16_000 * 2)
            return "  Test line\n"
        }
        XCTAssertEqual(captions.count, 3)
        XCTAssertEqual(captions.first?.text, "Test line")
        XCTAssertEqual(try XCTUnwrap(captions.first).end, 1.12, accuracy: 0.05)
        XCTAssertEqual(try XCTUnwrap(captions.dropFirst().first).start, 2.88, accuracy: 0.05)
        XCTAssertEqual(try XCTUnwrap(captions.last).end, 11.0, accuracy: 0.05)
        for (a, b) in zip(captions, captions.dropFirst()) { XCTAssertLessThanOrEqual(a.end, b.start + 0.0001) }
    }

    func testCutsAreAppliedBeforeCreatingNotes() throws {
        let edit = Edit(
            source: URL(fileURLWithPath: "/unused"), duration: 12,
            captions: [
                Caption(start: 0, end: 2, text: "First"),
                Caption(start: 2, end: 4, text: "Deleted cue"),
                Caption(start: 7, end: 10, text: "Later"),
            ], cuts: [TimeSpan(start: 2, end: 6)])
        let prompt = try NotePlan(edit: edit).prompt
        XCTAssertTrue(prompt.contains("[00:00:00] First"))
        XCTAssertTrue(prompt.contains("[00:00:03] Later"))
        XCTAssertFalse(prompt.contains("Deleted cue"))
    }

    func testLongTranscriptStaysWithinCoveBudgetAndIncludesClosingCue() throws {
        let cues = (0..<300).map { index in
            Caption(
                start: Double(index), end: Double(index + 1),
                text: "Cue \(index) " + String(repeating: "\u{1F30D}", count: 160))
        }
        let edit = Edit(source: URL(fileURLWithPath: "/unused"), duration: 300, captions: cues)
        let prompt = try NotePlan(edit: edit).prompt
        XCTAssertLessThanOrEqual(prompt.unicodeScalars.count, 12_000)
        XCTAssertTrue(prompt.contains("Cue 0 "))
        XCTAssertTrue(prompt.contains("Cue 299 "))
    }

    func testChapterTimesComeFromRetainedCuesEvenWhenModelInventsTimes() throws {
        let edit = Edit(
            source: URL(fileURLWithPath: "/unused"), duration: 15,
            captions: [
                Caption(start: 1, end: 3, text: "Start recording"),
                Caption(start: 5, end: 7, text: "Cut content"),
                Caption(start: 9.5, end: 12, text: "Export the movie"),
            ], cuts: [TimeSpan(start: 4, end: 8)])
        let plan = try NotePlan(edit: edit)
        let notes = plan.markdown(
            from: """
                # Screen recording
                A short guide.
                C2: Export the file
                C1: First steps
                C3: Extra chapter
                - 00:00:42 Impossible
                """)
        XCTAssertEqual(
            notes,
            """
            # Screen recording

            A short guide.

            ## Chapters

            - 00:00:00 First steps
            - 00:00:05 Export the file
            """)
        let fallback = plan.markdown(from: "# Demo\nC1: 00:27:29 Extra\n- 05:12 Invalid")
        XCTAssertTrue(fallback.contains("- 00:00:00 Start recording"))
        XCTAssertTrue(fallback.contains("- 00:00:05 Export the movie"))
        XCTAssertFalse(fallback.contains("Cut content"))
        XCTAssertFalse(fallback.contains("Invalid"))
    }

    func testShortWalkthroughMapsEveryStepAndParsesLabeledNotes() throws {
        let edit = Edit(
            source: URL(fileURLWithPath: "/unused"), duration: 11,
            captions: [
                Caption(start: 0.08, end: 3.04, text: "Choose a window"),
                Caption(start: 3.2, end: 7.2, text: "Generate captions"),
                Caption(start: 7.36, end: 10.88, text: "Export the video"),
            ])
        let plan = try NotePlan(edit: edit)
        XCTAssertTrue(plan.prompt.contains("C3: short heading about \"Export the video\""))
        let notes = plan.markdown(
            from: """
                **Title:** Make a tutorial
                Summary: Record, caption and export a movie.
                C3: Share
                **C1:** Record
                c2: Caption
                """)
        XCTAssertEqual(
            notes,
            """
            # Make a tutorial

            Record, caption and export a movie.

            ## Chapters

            - 00:00:00 Record
            - 00:00:03 Caption
            - 00:00:07 Share
            """)
        let missing = plan.markdown(from: "C1: Record\nC2: Caption")
        XCTAssertTrue(missing.hasPrefix("# Choose a window\n"))
        XCTAssertTrue(missing.hasSuffix("- 00:00:07 Export the video"))
    }

    func testSubsecondCuesShareOneChapterAndFullyTrimmedCuesCannotAnchorNotes() throws {
        var edit = Edit(
            source: URL(fileURLWithPath: "/unused"), duration: 1,
            captions: [
                Caption(start: 0.2, end: 0.4, text: "One"),
                Caption(start: 0.5, end: 0.7, text: "Two"),
            ])
        let notes = try NotePlan(edit: edit).markdown(from: "# Short")
        XCTAssertEqual(notes.components(separatedBy: "00:00:00").count, 2)
        edit.cuts = [TimeSpan(start: 0, end: 0.9)]
        XCTAssertThrowsError(try NotePlan(edit: edit))
    }
}
