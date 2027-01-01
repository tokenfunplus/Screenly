import AVFoundation
import XCTest

@testable import Screenly
@testable import ScreenlyCore

final class WorkflowTests: XCTestCase {
    private let movie = URL(fileURLWithPath: "/synthetic.mov")
    private var base: Project {
        Project(
            edit: Edit(
                source: movie, duration: 12,
                captions: [
                    .init(start: 1, end: 3, text: "First step"),
                    .init(start: 4, end: 6, text: "Repeat"),
                    .init(start: 7, end: 9, text: "Last step"),
                ]))
    }

    func testMovingMasksCoverScrollAndDoNotSaveLabels() throws {
        var tracker = MaskTracker(interval: 0.125, span: .init(start: 1, end: 3))
        let a = CGRect(x: 0.3, y: 0.55, width: 0.19, height: 0.05)
        let b = a.offsetBy(dx: 0.04, dy: 0.13)
        tracker.observe([(a, "mask@example.test")], at: 1, terms: [])
        tracker.observe([(b, "mask@example.test")], at: 1.125, terms: [])
        tracker.observe([(b, "mask@example.test")], at: 1.25, terms: [])
        XCTAssertEqual(tracker.results.count, 1)
        let mask = try XCTUnwrap(tracker.results.first)
        XCTAssertEqual(mask.start, 1)
        XCTAssertTrue(mask.area(at: 1.07).contains(CGPoint(x: 0.31, y: 0.43)))
        XCTAssertTrue(mask.area(at: 1.07).contains(CGPoint(x: 0.51, y: 0.31)))
        XCTAssertLessThan(mask.area(at: 1.2).height, 0.1)
        let data = try JSONEncoder().encode(mask)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("example"))
        XCTAssertEqual(try JSONDecoder().decode(PrivacyMask.self, from: data), mask)
    }

    func testRecheckingAfterAClipOnlyMarksCoveredGeometry() {
        var track = PrivacyMask(start: 0, end: 3, x: 0.2, y: 0.1, width: 0.3, height: 0.1)
        track.path = [.init(time: 0, rect: track.box), .init(time: 1, rect: track.box.offsetBy(dx: 0, dy: 0.4))]
        var clipped = PrivacyMask(start: 1.1, end: 2.5, x: 0.2, y: 0.5, width: 0.3, height: 0.1)
        XCTAssertTrue(track.covers(clipped))
        clipped.y = 0.7
        XCTAssertFalse(track.covers(clipped))
    }

    func testTrackingKeepsDuplicateAndReappearingLabelsSeparate() {
        var tracker = MaskTracker(interval: 0.125, span: .init(start: 0, end: 2))
        let first = CGRect(x: 0.3, y: 0.25, width: 0.2, height: 0.04)
        tracker.observe(
            [(first, "Name"), (first.offsetBy(dx: 0, dy: 0.4), "Name"), (first, nil)], at: 0, terms: ["name"])
        tracker.observe([(first, "Name")], at: 1.95, terms: ["name"])
        XCTAssertEqual(tracker.results.count, 4)
        XCTAssertEqual(tracker.results[2].effect, .solid)
        XCTAssertEqual(tracker.results.last?.end, 2)
    }

    func testPrivacyReportUsesFinalAudioClockAndExcludesRemovedText() {
        var edit = base.edit
        edit.cuts = [.init(start: 3, end: 7)]
        edit.speeds = [.init(start: 7, end: 9, rate: 2)]
        let mask = PrivacyMask(start: 1, end: 2, x: 0, y: 0, width: 0.5, height: 0.5)
        edit.masks = [mask]
        let report = PrivacyReview(
            edit: edit, masks: [mask], terms: ["Repeat", "step", "demo"],
            audio: [.init(start: 3.5, end: 3.8, text: "demo")], status: .checked)
        XCTAssertEqual(report.items.filter { $0.channel == .subtitle }.count, 2)
        XCTAssertEqual(report.items.first { $0.channel == .speech }?.sourceTime, 8)
        XCTAssertEqual(report.items.first { $0.channel == .picture }?.covered, true)
    }

    func testGlossaryPreservesTimingAndSeparatesSpokenText() throws {
        var project = base
        project.glossary = [
            .init(name: "Screenly", variants: ["Screly", "Screen Lee"], pronunciation: "Screen lee"),
            .init(name: "Cove", variants: ["Kove"], pronunciation: "Kohv"),
        ]
        project.edit.captions[0] = .init(
            start: 1, end: 3, text: "Screly", words: [.init(start: 1.2, end: 2.8, text: "Screly")])
        project.correctTranscript()
        XCTAssertEqual(project.edit.captions[0].text, "Screenly")
        XCTAssertEqual(project.edit.captions[0].alignedWords?.first?.start, 1.2)
        let entries = try XCTUnwrap(project.glossary)
        XCTAssertEqual(
            Glossary(entries).replacing("Screen Lee and Kove cover discovery"), "Screenly and Cove cover discovery")
        XCTAssertEqual(Glossary(entries, spoken: true).replacing("Screenly + Cove"), "Screen lee + Kohv")
        XCTAssertEqual(try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(project)), project)
    }

    func testCombinedGlossaryTermsDoNotRestoreRemovedWords() throws {
        var project = base
        project.glossary = [.init(name: "Screenly", variants: ["Screen Lee"], pronunciation: "")]
        let cue = Caption(
            start: 0, end: 4, text: "Screen Lee approved.",
            words: [
                .init(start: 0, end: 0.2, text: "Screen"), .init(start: 0.2, end: 0.5, text: "Lee"),
                .init(start: 0.5, end: 4, text: "approved"),
            ])
        project.edit.captions = [cue]
        project.manualCuts = [.init(start: 0, end: 0.5)]
        project.correctTranscript()
        let words = try XCTUnwrap(project.edit.captions.first?.alignedWords)
        XCTAssertEqual(words.count, 2)
        XCTAssertEqual(words[0].end, 0.5)
        XCTAssertEqual(project.timeline(pauses: []).captions.first?.text, "approved.")
        XCTAssertFalse(project.timeline(pauses: []).subtitles.contains("Screenly"))
        project.manualCuts = [.init(start: 0, end: 0.2)]
        XCTAssertEqual(project.corrected([cue]), [cue])
        let estimated = Caption(start: 0, end: 4, text: cue.text)
        XCTAssertEqual(project.corrected([estimated]), [estimated])
    }

    func testGlossaryUsesLiteralPunctuationAndDoesNotCascade() {
        let names = Glossary([
            .init(name: "B", variants: ["A+"], pronunciation: ""),
            .init(name: "C", variants: ["B"], pronunciation: ""),
        ])
        XCTAssertEqual(names.replacing("A+ B"), "B C")
        let language = Glossary([.init(name: "Cove", variants: ["\u{30B3}\u{30FC}\u{30D6}"], pronunciation: "")])
        XCTAssertEqual(language.replacing("\u{30B3}\u{30FC}\u{30D6}\u{3067}"), "Cove\u{3067}")
    }

    func testCameraRejectsInventedMovesAndKeepsManualFrames() throws {
        let plan = CameraPlan(actions: [
            .init(point: .init(time: 1, x: 0.2, y: 0.5), kind: "Click", zoom: 1.6, hold: 1.6),
            .init(point: .init(time: 7, x: 0.7, y: 0.9), kind: "Focus", zoom: 1.5, hold: 1.1),
        ])
        for bad in ["[]", "[[3,1.8,1.2]]", "[[1,8,2]]", "[[1,1.8,1],[1,1.7,1]]", "[[1,1.5,-2]]"] {
            XCTAssertThrowsError(try plan.selecting(bad))
        }
        var edit = base.edit
        let manual = ZoomKeyframe(time: 1.1, x: 0.5, y: 0.5, zoom: 2.4)
        edit.keyframes = [manual]
        let keys = plan.keyframes(edit: edit)
        XCTAssertTrue(keys.contains(manual))
        XCTAssertFalse(keys.contains { $0.directed == true && $0.time < 6 })
        let directed = try plan.selecting("[[2,1.7,2]]")
        edit.keyframes = directed.keyframes(edit: edit)
        XCTAssertEqual(RenderScene(edit).camera(at: 8).zoom, 1.7, accuracy: 0.001)
        XCTAssertEqual(directed.keyframes(edit: edit), edit.keyframes)
    }

    func testCameraFindsVisualChangesWithoutClicks() throws {
        let pixels = [UInt8](repeating: 0, count: 64 * 36)
        var frame = pixels
        for i in 0..<8 { frame[i] = 255 }
        let action = try XCTUnwrap(CameraPlan.change(from: pixels, to: frame, time: 1))
        XCTAssertLessThan(action.point.x, 0.2)
        XCTAssertLessThan(action.point.y, 0.2)
        XCTAssertNil(CameraPlan.change(from: frame, to: frame, time: 1))
    }

    func testComparisonIsReversibleAndPreservesOtherCuts() throws {
        var project = base
        project.manualCuts = [.init(start: 2, end: 3)]
        project.semantic = SemanticEdit(decisions: [.init(id: 1, reason: .repetition, remove: false)])
        project.edit.speeds = [.init(start: 4, end: 6, rate: 2)]
        let snapshot = project
        let pair = try XCTUnwrap(CutComparison(project: project, pauses: [], line: 1))
        XCTAssertEqual(pair.before.outputDuration - pair.after.outputDuration, 1, accuracy: 0.0001)
        XCTAssertTrue(pair.before.subtitles.contains("Repeat"))
        XCTAssertFalse(pair.after.subtitles.contains("Repeat"))
        XCTAssertEqual(pair.before.outputTime(at: 2), pair.before.outputTime(at: 3))
        XCTAssertEqual(project, snapshot)
        XCTAssertNil(CutComparison(project: project, pauses: [], line: 99))
    }

    func testComparisonDoesNotSplitTheRetainedShortSentence() throws {
        var project = base
        project.semantic = SemanticEdit(decisions: [.init(id: 0, reason: .repetition)])
        let pair = try XCTUnwrap(CutComparison(project: project, pauses: [], line: 0))
        XCTAssertGreaterThanOrEqual(pair.after.outputTime(at: 6) - pair.after.outputTime(at: 4), 2)
    }

    func testPrivacyRecheckCatchesMovementBetweenShortClipBoundaries() {
        var moving = PrivacyMask(start: 0, end: 1, x: 0.2, y: 0.2, width: 0.2, height: 0.1)
        var fixed = moving
        fixed.start = 0.1
        fixed.end = 0.16
        moving.path = [
            .init(time: 0, rect: moving.box),
            .init(time: 0.125, rect: moving.box.offsetBy(dx: 0.3, dy: 0)),
        ]
        XCTAssertFalse(moving.covers(fixed))
        fixed.end = 0.125
        XCTAssertTrue(moving.covers(fixed))
        var incoming = fixed
        incoming.path = [
            .init(time: 0.11, rect: fixed.box),
            .init(time: 0.12, rect: fixed.box.offsetBy(dx: 0, dy: 0.35)),
        ]
        XCTAssertFalse(moving.covers(incoming))
    }

    func testShortsDropsWordsOutsideBothCaptionBoundaries() throws {
        let edit = Edit(
            source: movie, duration: 150, clicks: [.init(time: 63, x: 0.3, y: 0.5)],
            captions: [
                .init(
                    start: 52, end: 62, text: "Earlier Welcome",
                    words: [
                        .init(start: 53, end: 54, text: "Earlier"), .init(start: 60.2, end: 61.5, text: "Welcome"),
                    ]),
                .init(
                    start: 118, end: 124, text: "Goodbye Later",
                    words: [
                        .init(start: 119, end: 119.9, text: "Goodbye"), .init(start: 121, end: 123, text: "Later"),
                    ]),
            ])
        let short = DeliveryPlatform.shorts.version(of: edit)
        XCTAssertEqual(short.captions.map(\.text), ["Welcome", "Goodbye"])
        XCTAssertEqual(short.captions.first?.start, 60)
        XCTAssertEqual(short.captions.last?.end, 120)
        XCTAssertFalse(short.subtitles.contains("Earlier"))
        XCTAssertFalse(short.subtitles.contains("Later"))
        XCTAssertTrue(short.subtitles.contains("00:00:58,000 --> 00:01:00,000"))
        XCTAssertEqual(edit.captions.first?.text, "Earlier Welcome")
    }

    func testExcerptUsesEditedTimeAndEstimatedWords() {
        var edit = Edit(
            source: movie, duration: 12, captions: [.init(start: 4, end: 8, text: "One Two Six Ten")],
            cuts: [.init(start: 0, end: 2)])
        edit.speeds = [.init(start: 4, end: 8, rate: 2)]
        let clip = edit.excerpt(from: 2.5, to: 3.5)
        XCTAssertEqual(clip.captions.first?.text, "Two Six")
        XCTAssertNil(clip.captions.first?.words)
        XCTAssertEqual(clip.outputDuration, 1, accuracy: 0.001)
    }

    func testBatchKeepsOriginalAndMapsPlatformSubtitles() throws {
        var edit = Edit(
            source: movie, duration: 140, clicks: [.init(time: 120, x: 0.1, y: 0.2)],
            captions: [.init(start: 3, end: 4, text: "Intro"), .init(start: 119, end: 121, text: "Action")],
            cuts: [.init(start: 5, end: 10)])
        edit.masks = [.init(start: 119, end: 121, x: 0.1, y: 0.1, width: 0.6, height: 0.4)]
        let jobs = RenderDelivery.batch(
            edit: edit, platforms: Set(DeliveryPlatform.allCases), options: .init(),
            directory: movie.deletingLastPathComponent(), subtitles: true)
        XCTAssertEqual(jobs.count, 6)
        XCTAssertTrue(RenderDelivery.valid(jobs))
        XCTAssertEqual(Set(jobs.map(\.url)).count, 6)
        let short = try XCTUnwrap(jobs.first { $0.edit.style.aspect == .portrait }?.edit)
        XCTAssertEqual(short.outputDuration, 60, accuracy: 0.001)
        XCTAssertTrue(short.subtitles.contains("Action"))
        XCTAssertFalse(short.subtitles.contains("Intro"))
        XCTAssertEqual(short.masks, edit.masks)
        XCTAssertNil(edit.style.aspect)
        XCTAssertEqual(jobs.last?.edit.style.aspect, .vertical)
        XCTAssertEqual(jobs.first?.edit.outputDuration, 135)
    }
}
