import Foundation
import XCTest

@testable import ScreenlyCore

final class StudioTests: XCTestCase {
    let source = URL(fileURLWithPath: "/synthetic.mov")

    func fixture() -> Project {
        var edit = Edit(source: source, duration: 12)
        edit.clicks = [PointerSample(time: 4, x: 0.2, y: 0.8)]
        edit.captions = [
            Caption(
                start: 1, end: 3, text: "Um, open.",
                words: [
                    TimedWord(start: 1, end: 1.8, text: "Um"), TimedWord(start: 1.8, end: 3, text: "open"),
                ]),
            Caption(start: 3, end: 5, text: "Record."),
            Caption(start: 6, end: 8, text: "Save the file."),
        ]
        return Project(edit: edit)
    }

    func testUnambiguousTrimEdgesAcrossLanguages() throws {
        let edit = fixture().edit
        for request in [
            "Trim the first 0.3 seconds", "\u{526a}\u{6389}\u{5f00}\u{5934}0.3\u{79d2}",
            "\u{6700}\u{521d}\u{306e}0.3\u{79d2}\u{3092}\u{524a}\u{9664}",
        ] {
            let choice = try XCTUnwrap(AssistantPlan.explicitTrim(request, edit: edit))
            XCTAssertEqual(choice.action, .trimStart)
            XCTAssertEqual(choice.seconds, 0.3)
        }
        XCTAssertEqual(try AssistantPlan.explicitTrim("Cut the last 5 seconds", edit: edit)?.action, .trimEnd)
        XCTAssertNil(try AssistantPlan.explicitTrim("Keep the first 5 seconds", edit: edit))
        XCTAssertThrowsError(try AssistantPlan.explicitTrim("Remove the first 12 seconds", edit: edit))
    }

    func testRepeatedTakeSplitAcrossASRLines() async throws {
        let lines = ["Welcome to the short", "video.", "Welcome to the short", "video."]
        let edit = Edit(
            source: source, duration: 8,
            captions: lines.enumerated().map {
                Caption(start: Double($0.offset * 2), end: Double($0.offset * 2 + 2), text: $0.element)
            })
        let plan = try await SemanticPlanner(edit: edit).plan(
            progress: { _ in }, generate: { _ in "L1 KEEP\nL2 KEEP\nL3 REPEAT\nL4 KEEP" })
        XCTAssertEqual(plan.decisions.map(\.id), [0, 1])
    }

    func testAssistantOnlyActsOnVisibleLines() throws {
        var project = fixture()
        XCTAssertTrue(project.removeRange(.init(start: 3, end: 5)))
        let edit = project.timeline(pauses: [])
        let prompt = try AssistantPlan.prompt(request: "Find save", edit: edit)
        XCTAssertFalse(prompt.contains("Record."))
        for response in [
            #"{"action":"keep","lines":[2]}"#, #"{"action":"zoom","lines":[1,1]}"#,
            #"{"action":"remove","lines":[-1]}"#, #"{"action":"trimEnd","seconds":100}"#,
            #"{"action":"keep","lines":[]}"#, #"{"action":"open","lines":[1]}"#,
        ] {
            XCTAssertThrowsError(try AssistantPlan.parse(response, edit: edit))
        }
        let plan = try AssistantPlan.parse(#"{"action":"keep","lines":[3]}"#, edit: edit)
        let next = try plan.apply(to: project, pauses: [])
        XCTAssertEqual(next.timeline(pauses: []).outputDuration, 2, accuracy: 0.001)
        XCTAssertEqual(next.timeline(pauses: []).spokenLines, [2])
        XCTAssertEqual(project.timeline(pauses: []), edit)
    }

    func testAssistantTrimUsesEditedTimeAndZoomFollowsClick() throws {
        var project = fixture()
        project.edit.speeds = [.init(start: 0, end: 4, rate: 2)]
        let edit = project.timeline(pauses: [])
        let trim = try AssistantPlan.parse(#"{"action":"trimStart","seconds":1.2}"#, edit: edit)
        XCTAssertEqual(try trim.apply(to: project, pauses: []).start, 2.4, accuracy: 0.001)
        let zoom = try AssistantPlan.parse(#"{"action":"zoom","lines":[2]}"#, edit: edit)
        let next = try zoom.apply(to: project, pauses: [])
        XCTAssertEqual(next.edit.keyframes?.first?.x, 0.2)
        XCTAssertEqual(next.edit.keyframes?.last?.zoom, 1)
    }

    func testMontageProtectsActivityAndAcceleratesWaits() throws {
        let project = fixture()
        let pauses = [TimeSpan(start: 3.5, end: 4.7), TimeSpan(start: 8.2, end: 11.6)]
        let suggestion = SemanticEdit(decisions: [.init(id: 1, reason: .mistake)])
        let tutorial = try project.autoStyle(.tutorial, decisions: suggestion, pauses: pauses, active: [4.0])
        XCTAssertEqual(tutorial.semantic?.decisions.count, 0)
        XCTAssertEqual(tutorial.manualRanges, [pauses[1]])
        let demo = try project.autoStyle(.demo, decisions: suggestion, pauses: pauses, active: [4.0])
        XCTAssertEqual(demo.edit.speeds?.first?.rate, 4)
        XCTAssertEqual(demo.timeline(pauses: pauses).outputDuration, 9.45, accuracy: 0.001)
        XCTAssertTrue(demo.manualRanges.isEmpty)
        var long = project
        long.edit.duration = 300
        long.end = 300
        let social = try long.autoStyle(.social, decisions: nil, pauses: [], active: [])
        XCTAssertLessThanOrEqual(social.timeline(pauses: []).outputDuration, 30)
        XCTAssertEqual(social.edit.style.aspect, .portrait)
        let chosen = try long.autoStyle(
            .social, decisions: nil, pauses: [], active: [], shortSeconds: 15, highlight: 75)
        XCTAssertEqual(chosen.start, 75, accuracy: 0.001)
        XCTAssertEqual(chosen.end, 90, accuracy: 0.02)
    }

    func testJoinPreservesLaterDecisionsAndSpellingCorrections() throws {
        var original = fixture()
        try original.apply(.init(decisions: [.init(id: 2, reason: .mistake)]))
        XCTAssertFalse(original.canJoinCaption(at: 1))
        original.correctMatches("open", with: "start")
        XCTAssertEqual(original.edit.captions[0].alignedWords?.last?.start, 1.8)
        original.joinCaption(at: 0)
        XCTAssertEqual(original.edit.captions[0].text, "Um, start. Record.")
        XCTAssertEqual(original.semantic?.decisions.first?.id, 1)
        XCTAssertEqual(original.timeline(pauses: []).spokenLines, [0])
    }

    func testCustomFillersPreserveAlignedSpeech() throws {
        let original = fixture()
        let result = try original.cleaningFillers("um, uh", pauses: [])
        XCTAssertEqual(result.manualRanges, [.init(start: 1, end: 1.8)])
        let edit = result.timeline(pauses: [])
        XCTAssertEqual(edit.narrationCues(at: 2), [Caption(start: 1.8, end: 3, text: "open.")])
        XCTAssertThrowsError(try original.cleaningFillers("unknown", pauses: []))
        XCTAssertEqual(original.edit.captions[0].text, "Um, open.")
    }

    func testDubbingKeepsHiddenSpeechCutsAndReplacesOnlyOverlap() throws {
        var project = fixture()
        try project.apply(.init(decisions: [.init(id: 1, reason: .repetition)]))
        var lines = project.timeline(pauses: []).narrationCues()
        XCTAssertEqual(lines.count, 2)
        lines[0].text = "Open the app."
        project.localizeLines(lines)
        XCTAssertEqual(project.timeline(pauses: []).spokenLines, [0, 2])
        XCTAssertEqual(project.edit.captions[1].text, "Record.")
        let a = Voiceover(url: source, start: 1, end: 3)
        let b = Voiceover(url: source, start: 6, end: 8)
        try project.mix([a, b])
        let c = Voiceover(url: source, start: 1.5, end: 3)
        try project.mix([c])
        XCTAssertEqual(project.edit.voiceovers, [c, b])
        XCTAssertThrowsError(try project.mix([a, c]))
        XCTAssertTrue(Edit.supportsVoice("melo-zh-en", language: "zh"))
        XCTAssertFalse(Edit.supportsVoice("supertonic-3-ja", language: "en"))
    }

    func testScreenReviewRulesAndCoordinates() throws {
        XCTAssertTrue(FrameReview.sensitive("Contact demo@example.test", terms: []))
        XCTAssertTrue(FrameReview.sensitive("Call (415) 555 0100", terms: []))
        XCTAssertTrue(FrameReview.sensitive("Demo User", terms: ["demo"]))
        XCTAssertFalse(FrameReview.sensitive("Save as MP4", terms: []))
        let mask = FrameReview.mask(
            rect: CGRect(x: 0, y: 0.8, width: 0.4, height: 0.2), seconds: 0, interval: 0.8, duration: 1.0)
        XCTAssertEqual(mask.y, 0, accuracy: 0.00001)
        XCTAssertEqual(mask.start, 0)
        XCTAssertEqual(mask.x, 0)
        XCTAssertLessThan(mask.height, 0.25)
        let edit = fixture().edit
        XCTAssertEqual(edit.sceneMoment(edit.scenes[0]), 4.4, accuracy: 0.001)
    }

    func testCacheSeparatesModelLanguageAndInputRevision() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appending(path: "audio.wav")
        try Data([1]).write(to: file)
        func cache(_ id: String = "model", _ language: String = "en") throws -> TranscriptCache {
            try TranscriptCache(url: file, model: id, language: language, root: root)
        }
        let cue = Caption(start: 0, end: 1, text: "Hello")
        try cache().save(cue)
        XCTAssertEqual(try cache().load(start: 0, end: 1), cue)
        XCTAssertNil(try cache("other").load(start: 0, end: 1))
        XCTAssertNil(try cache("model", "zh").load(start: 0, end: 1))
        try Data([1, 2]).write(to: file)
        XCTAssertNil(try cache().load(start: 0, end: 1))
    }
}
