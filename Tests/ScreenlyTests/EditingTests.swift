import Foundation
import XCTest

@testable import Screenly
@testable import ScreenlyCore

final class EditingTests: XCTestCase {
    private let source = URL(fileURLWithPath: "/fixture.mov")

    private func fixture() -> Project {
        let cue = Caption(
            start: 1, end: 4, text: "Make one take.",
            words: [
                TimedWord(start: 1, end: 2, text: "Make"),
                TimedWord(start: 2, end: 3, text: "one"),
                TimedWord(start: 3, end: 4, text: "take"),
            ])
        return Project(
            edit: Edit(
                source: source, duration: 8,
                captions: [
                    cue, Caption(start: 5, end: 7, text: "Now export."),
                ]))
    }

    func testManualWordCutRetimesExportAndRestoresOriginal() throws {
        var project = fixture()
        let original = project.edit
        let cue = original.captions[0]
        XCTAssertEqual(cue.alignedWords?.map(\.text), ["Make ", "one ", "take."])
        let range = TimeSpan(start: 2, end: 3)
        XCTAssertTrue(project.removeRange(range))
        XCTAssertFalse(project.removeRange(range))
        let rendered = project.timeline(pauses: [])
        XCTAssertEqual(rendered.outputDuration, 7)
        XCTAssertTrue(rendered.subtitles.contains("Make take."))
        XCTAssertTrue(rendered.subtitles.contains("00:00:04,000 --> 00:00:06,000\nNow export."))
        XCTAssertEqual(project.edit, original)
        XCTAssertEqual(project.speechCutDuration, 0)
        project.restoreRange(range)
        XCTAssertEqual(project.timeline(pauses: []), original)
    }

    func testManualRangesMergeAndRestoreMiddle() {
        var project = fixture()
        XCTAssertFalse(project.removeRange(.init(start: -1, end: 2)))
        XCTAssertFalse(project.removeRange(.init(start: 0, end: 8)))
        XCTAssertTrue(project.removeRange(.init(start: 0, end: 2)))
        XCTAssertTrue(project.removeRange(.init(start: 1, end: 4)))
        XCTAssertEqual(project.manualRanges, [.init(start: 0, end: 4)])
        project.restoreRange(.init(start: 1, end: 3))
        XCTAssertEqual(project.manualRanges, [.init(start: 0, end: 1), .init(start: 3, end: 4)])
        XCTAssertEqual(project.timeline(pauses: []).outputDuration, 6)
        XCTAssertFalse(project.removeRange(.init(start: 1, end: 8)))
    }

    func testManualRemovalCannotBringBackRejectedSpeech() throws {
        var project = fixture()
        project.start = 1
        project.end = 7
        try project.apply(.init(decisions: [.init(id: 0, reason: .mistake)]))
        XCTAssertFalse(project.removeRange(.init(start: 4, end: 7)))
        XCTAssertEqual(project.timeline(pauses: []).outputDuration, 3)
        XCTAssertTrue(project.removeRange(.init(start: 5, end: 6)))
        XCTAssertEqual(project.speechCutDuration, 3)
    }

    func testSafeRemappingOnRegeneration() throws {
        var project = fixture()
        try project.apply(.init(decisions: [.init(id: 1, reason: .repetition)]))
        var newCues = project.edit.captions
        newCues.insert(.init(start: 0, end: 0.8, text: "Opening"), at: 0)
        newCues[2] = .init(start: 5.2, end: 6.8, text: "Now export!")
        project.replaceCaptions(newCues)
        XCTAssertEqual(project.semantic?.decisions.first?.id, 2)
        XCTAssertFalse(project.timeline(pauses: []).subtitles.contains("Now export!"))
        newCues[2].text = "A different line."
        project.replaceCaptions(newCues)
        XCTAssertNil(project.semantic)
        XCTAssertTrue(project.timeline(pauses: []).subtitles.contains("A different line."))
    }

    func testEditingAWordAndSplittingPreserveTimesAndAISelections() throws {
        var project = fixture()
        try project.apply(.init(decisions: [.init(id: 1, reason: .filler)]))
        project.correctWord(in: 0, index: 1, text: "another")
        XCTAssertEqual(project.edit.captions[0].text, "Make another take.")
        project.retimeWord(in: 0, index: 1, start: 1.8, end: 3.1)
        let updated = project.edit.captions[0]
        XCTAssertEqual(updated.alignedWords?[0].end, 1.8)
        XCTAssertEqual(updated.alignedWords?[2].start, 3.1)
        project.splitCaption(at: 0, after: 1)
        XCTAssertEqual(project.edit.captions.map(\.text), ["Make another", "take.", "Now export."])
        XCTAssertEqual(project.edit.captions[1].start, 3.1)
        XCTAssertEqual(project.semantic?.decisions.first?.id, 2)
        project.retimeCaption(at: 1, start: 2, end: 6)
        XCTAssertEqual(project.edit.captions[1].start, 3.1)
        XCTAssertEqual(project.edit.captions[1].end, 5)
        XCTAssertEqual(project.edit.captions[1].alignedWords?.first?.end, 5)
    }

    func testEstimatedTimingAndStaleWordsAreNonDestructive() {
        var stale = fixture().edit.captions[0]
        stale.text = "My corrected transcript."
        XCTAssertNil(stale.alignedWords)
        XCTAssertEqual(TimedWord.joined(stale.timedWords), stale.text)
        for text in ["Hello, world!", "\u{8FD9}\u{662F}\u{793A}\u{4F8B}", "\u{6620}\u{50CF}\u{3067}\u{3059}\u{3002}"] {
            let cue = Caption(start: 2, end: 7, text: text)
            let words = cue.timedWords
            XCTAssertEqual(TimedWord.joined(words), text)
            XCTAssertEqual(words.first?.start, 2)
            XCTAssertEqual(words.last?.end, 7)
            for pair in zip(words, words.dropFirst()) { XCTAssertEqual(pair.0.end, pair.1.start) }
        }
        XCTAssertEqual(
            TimedWord.joined([
                .init(start: 0, end: 1, text: "one"),
                .init(start: 1, end: 2, text: "two"),
            ]), "one two")
    }

    func testExportAccountsForManualCutsAndSpeedChanges() {
        var project = fixture()
        project.edit.speeds = [.init(start: 0, end: 6, rate: 2)]
        XCTAssertTrue(project.removeRange(.init(start: 2, end: 3)))
        let output = project.timeline(pauses: [])
        XCTAssertEqual(output.outputDuration, 4.5)
        XCTAssertTrue(output.subtitles.contains("00:00:02,000 --> 00:00:03,500\nNow export."))
    }

    func testVersionRetentionAndProjectLibrary() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let movie = folder.appending(path: "sample.mp4")
        try Data([1, 2, 3]).write(to: movie)
        let file = folder.appending(path: try Project.file(for: movie).lastPathComponent)
        var project = fixture()
        project.edit.source = movie
        project.splits = [2, 3]
        try project.save(to: file)
        for index in 0..<15 {
            project.notes = String(index)
            try ProjectStore.checkpoint(project, for: file)
        }
        let versions = try ProjectStore.versions(for: file)
        XCTAssertEqual(versions.count, 12)
        let recovered = try Project.load(from: XCTUnwrap(versions.first?.id), movie: movie, duration: 8)
        XCTAssertEqual(recovered.splits, [2, 3])
        let current = try ProjectStore.recent(in: folder)
        XCTAssertEqual(current.count, 1)
        XCTAssertEqual(current.first?.current, true)
        try Data([9]).write(to: movie)
        XCTAssertEqual(try ProjectStore.recent(in: folder).first?.current, false)
    }

    @MainActor
    func testTrimCannotResurrectRejectedSpeechAfterMultipleManualCuts() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        var project = fixture()
        project.start = 1
        try project.apply(.init(decisions: [.init(id: 0, reason: .mistake)]))
        XCTAssertTrue(project.removeRange(.init(start: 4, end: 5)))
        XCTAssertTrue(project.removeRange(.init(start: 7, end: 8)))
        let editor = Editor(project: project, file: folder.appending(path: "project.json"))
        defer { editor.close() }
        XCTAssertEqual(editor.edit.kept, [.init(start: 5, end: 7)])
        editor.trim(start: false, to: 4.5)
        editor.trim(start: true, to: 7.5)
        XCTAssertEqual(editor.project, project)
        XCTAssertEqual(editor.edit.kept, [.init(start: 5, end: 7)])
        XCTAssertFalse(editor.edit.subtitles.contains("Make one take."))
        editor.trim(start: false, to: 6.5)
        XCTAssertEqual(editor.edit.kept, [.init(start: 5, end: 6.5)])
    }

    @MainActor
    func testUndoRedoSelectionAndInvalidTrim() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let editor = Editor(project: fixture(), file: folder.appending(path: "project.json"))
        defer { editor.close() }
        editor.seek(2)
        editor.split()
        XCTAssertEqual(editor.project.splits, [2])
        XCTAssertEqual(editor.selection, .init(start: 2, end: 8))
        editor.deleteSelection()
        XCTAssertEqual(editor.duration, 2)
        editor.trim(start: true, to: 5)
        XCTAssertEqual(editor.project.start, 0)
        editor.undo()
        XCTAssertEqual(editor.duration, 8)
        XCTAssertTrue(editor.canRedo)
        editor.redo()
        XCTAssertEqual(editor.duration, 2)
        editor.undo()
        editor.project.notes = "After undo"
        XCTAssertFalse(editor.canRedo)
        editor.saveVersion()
        XCTAssertFalse(editor.versions.isEmpty)
    }
}
