import Foundation
import XCTest

@testable import ScreenlyCore

final class SemanticEditTests: XCTestCase {
    func movie(_ text: [String]) -> Edit {
        let cues = text.enumerated().map { i, line in
            Caption(start: Double(i * 2), end: Double(i * 2 + 1), text: line)
        }
        return Edit(source: URL(fileURLWithPath: "/test.mp4"), duration: Double(text.count * 2), captions: cues)
    }

    func testCorrectionFillerRepeatAndRestore() async throws {
        let original = movie([
            "Open a window", "Set 15 fps", "Sorry, start over", "Set 30 fps",
            "Um", "Enable audio", "Enable audio!", "Start",
        ])
        var project = Project(edit: original)
        let planner = try SemanticPlanner(edit: project.speechForEditing)
        let edit = try await planner.plan(progress: { _ in }) { _ in
            """
            L1 KEEP
            L2 KEEP
            L3 MISTAKE
            L4 KEEP
            L5 FILLER
            L6 KEEP
            L7 REPEAT
            L8 KEEP
            """
        }
        XCTAssertEqual(edit.decisions.map(\.id), [1, 2, 4, 5])
        XCTAssertEqual(edit.decisions.map(\.reason), [.mistake, .mistake, .filler, .repetition])
        try project.apply(edit)
        let output = project.timeline(pauses: [])
        XCTAssertEqual(output.outputDuration, 12)
        XCTAssertFalse(output.subtitles.contains("15 fps"))
        XCTAssertTrue(output.subtitles.contains("00:00:04,000 --> 00:00:05,000\nSet 30 fps"))
        XCTAssertFalse(try NotePlan(edit: output).prompt.contains("Sorry"))
        XCTAssertEqual(project.speechForEditing, original)
        project.semantic?.decisions[0].remove = false
        XCTAssertEqual(project.timeline(pauses: []).outputDuration, 13)
        let encoded = try JSONEncoder().encode(project)
        XCTAssertEqual(try JSONDecoder().decode(Project.self, from: encoded), project)
        project.semantic?.enabled = false
        XCTAssertEqual(project.timeline(pauses: []), original)
        XCTAssertEqual(project.edit, original)
    }

    func testTrimPartialCaptionAndPausesAreRespected() async throws {
        var project = Project(edit: movie(["Trimmed away", "Partial", "Filler", "Last"]))
        project.start = 2.5
        project.removePauses = true
        let result = try await SemanticPlanner(edit: project.speechForEditing).plan(progress: { _ in }) { prompt in
            XCTAssertFalse(prompt.contains("Trimmed away"))
            return "L1 MISTAKE\nL2 FILLER\nL3 KEEP"
        }
        XCTAssertEqual(result.decisions.map(\.id), [2])
        try project.apply(result)
        let output = project.timeline(pauses: [TimeSpan(start: 3.2, end: 3.95), TimeSpan(start: 5.08, end: 5.8)])
        XCTAssertEqual(output.outputDuration, 2.9, accuracy: 0.001)
        XCTAssertEqual(project.speechCutDuration, 1, accuracy: 0.001)
        let silence = project.timeline(pauses: []).outputDuration - output.outputDuration
        XCTAssertEqual(
            project.speechCutDuration + silence, project.end - project.start - output.outputDuration, accuracy: 0.001)
        XCTAssertTrue(output.subtitles.contains("Partial"))
        XCTAssertFalse(output.subtitles.contains("Filler"))
        XCTAssertTrue(output.subtitles.contains("00:00:00,900 --> 00:00:01,900\nLast"))
    }

    func testRejectsIncompleteAndUnsafeOutput() async throws {
        let planner = try SemanticPlanner(edit: movie(["First", "Second"]))
        for response in [
            "", "L1 KEEP", "L1 FILLER\nL1 KEEP", "L2 KEEP\nL1 FILLER",
            "L1 DROP\nL2 KEEP", "L1 MISTAKE\nL2 FILLER", "L1 FILLER\nL2 KEEP\nL3 KEEP",
        ] {
            do {
                _ = try await planner.plan(progress: { _ in }) { _ in response }
                XCTFail("Unexpected edit")
            } catch is SemanticIssue {}
        }
    }

    func testBatchBoundariesAndLongUnicodeCaptions() async throws {
        var lines = (0..<57).map { "Unique line \($0) " + String(repeating: "\u{3042}", count: 285) }
        lines[23] = "Repeat across seam"
        lines[24] = lines[23]
        lines[29] = String(repeating: "\u{4E2D}", count: 500)
        var calls = 0
        let result = try await SemanticPlanner(edit: movie(lines)).plan(progress: { _ in }) { prompt in
            calls += 1
            XCTAssertLessThanOrEqual(prompt.unicodeScalars.count, 12_000)
            let input = prompt.components(separatedBy: "Transcript:\n").last!.split(separator: "\n")
            return input.enumerated().map { i, line in
                "L\(i+1) " + (line.contains("\u{4E2D}") ? "FILLER" : "KEEP")
            }.joined(separator: "\n")
        }
        XCTAssertEqual(calls, 3)
        XCTAssertEqual(result.decisions.map(\.id), [23])
    }

    func testLegacyProjectsAndNoSuggestions() async throws {
        var project = Project(edit: movie(["One", "Two"]))
        let legacy = try JSONEncoder().encode(project)
        XCTAssertFalse(String(decoding: legacy, as: UTF8.self).contains("semantic"))
        XCTAssertNil(try JSONDecoder().decode(Project.self, from: legacy).semantic)
        let plan = try await SemanticPlanner(edit: project.edit).plan(progress: { _ in }) { _ in "L1 KEEP\nL2 KEEP" }
        try project.apply(plan)
        XCTAssertTrue(plan.decisions.isEmpty)
        XCTAssertEqual(project.timeline(pauses: []), project.edit)
    }

    func testCopiedNoteLabelsDoNotBecomeHeadings() throws {
        let plan = try NotePlan(edit: movie(["Window setup", "Export"]))
        let markdown = plan.markdown(
            from:
                "Title: a specific title for the whole video\nSummary: one sentence covering the whole video\nC1: Start"
        )
        XCTAssertTrue(markdown.hasPrefix("# Window setup\n"))
        XCTAssertFalse(markdown.contains("whole video"))
    }
}
