import XCTest

@testable import ScreenlyCore

final class GuidePlannerTests: XCTestCase {
    private let source = URL(fileURLWithPath: "/synthetic.mov")

    func testRecordingPrefersActionsAndCollapsesDoubleClicks() {
        var edit = Edit(
            source: source, duration: 8,
            clicks: [
                .init(time: 2.4, x: 0.8, y: 0.6),
                .init(time: 2.2, x: 0.11, y: 0.4),
                .init(time: 2, x: 0.1, y: 0.4),
                .init(time: 5, x: 1.2, y: 0.4),
            ], captions: [.init(start: 2, end: 2.3, text: "Select    the file.")])
        edit.capture = .init(
            markers: [7, 2], shortcuts: [.init(start: 4, end: 5, text: "\u{21E7}\u{2318}S")])
        let steps = GuidePlanner.steps(for: edit)
        XCTAssertEqual(
            steps.map(\.text),
            [
                "Select the file.", L("Click the highlighted control."),
                localizedFormat("Press %@.", "\u{21E7}\u{2318}S"), L("Review the highlighted moment."),
            ])
        XCTAssertEqual(steps.compactMap(\.point), [CGPoint(x: 0.1, y: 0.4), CGPoint(x: 0.8, y: 0.6)])
        XCTAssertEqual(steps.first?.time, 1.94)
        XCTAssertEqual(steps.last?.time, 7)
    }

    func testMarkersCanFollowNarrationWithoutBorrowingHiddenOrPrivateText() {
        var edit = Edit(
            source: source, duration: 12,
            clicks: [.init(time: 1.5, x: 0.4, y: 0.5)],
            captions: [
                .init(start: 0, end: 1, text: "Select a window."),
                .init(start: 5, end: 6, text: "demo@example.test"),
                .init(start: 7, end: 8, text: "Save the video."),
            ], cuts: [.init(start: 3.5, end: 4)])
        edit.capture = .init(markers: [2.8, 4.1, 6.5, 10.1])
        let review = L("Review the highlighted moment.")
        XCTAssertEqual(
            GuidePlanner.steps(for: edit).map(\.text),
            [L("Click the highlighted control."), "Select a window.", review, review, review])
        edit.captions.append(.init(start: 3, end: 3.4, text: "Removed"))
        edit.captions.sort { $0.start < $1.start }
        XCTAssertEqual(GuidePlanner.steps(for: edit)[2].text, review)
        edit.style.showCaptions = false
        XCTAssertEqual(GuidePlanner.steps(for: edit)[1].text, review)
    }

    func testClicksNearCutsNeverCrossIntoRemovedFootage() {
        var edit = Edit(
            source: source, duration: 9,
            clicks: [1, 1.95, 2, 2.11, 6, 8.9].map { .init(time: $0, x: 0.3, y: 0.3) },
            cuts: [.init(start: 0, end: 1), .init(start: 2, end: 2.1), .init(start: 6, end: 9)])
        edit.capture = .init(markers: [0, 2.05, 7], shortcuts: [.init(start: 6.5, end: 8, text: "\u{2318}Z")])
        let steps = GuidePlanner.steps(for: edit)
        XCTAssertEqual(steps.map(\.time), [1, 1.95 - 0.06, 2.1])
        XCTAssertTrue(steps.allSatisfy { $0.point != nil })
        XCTAssertNil(GuidePlanner.step(at: 0.9, in: edit))
        XCTAssertNil(GuidePlanner.step(at: 2, in: edit))
        XCTAssertEqual(GuidePlanner.step(at: 2.1, in: edit)?.time, 2.1)
        XCTAssertNil(GuidePlanner.step(at: 9, in: edit))
        XCTAssertNil(GuidePlanner.step(at: .nan, in: edit))
    }

    func testCaptionStepsOnlyQuoteWordsFullyInsideTheKeptSpan() {
        let cue = Caption(
            start: 0, end: 5, text: "Skip Open removed Save Discard",
            words: [
                .init(start: 0, end: 1, text: "Skip"), .init(start: 1, end: 2, text: "Open"),
                .init(start: 2, end: 3, text: "removed"), .init(start: 3, end: 4, text: "Save"),
                .init(start: 4, end: 5, text: "Discard"),
            ])
        var edit = Edit(
            source: source, duration: 5, captions: [cue],
            cuts: [.init(start: 0, end: 0.75), .init(start: 2, end: 3), .init(start: 4.5, end: 5)])
        XCTAssertEqual(GuidePlanner.steps(for: edit).map(\.text), ["Open", "Save"])
        edit.captions[0].words = nil
        XCTAssertTrue(GuidePlanner.steps(for: edit).allSatisfy { $0.text == L("Follow the example shown here.") })
    }

    func testPrivateOrHiddenLabelsAreNotSuggested() {
        var edit = Edit(
            source: source, duration: 8, clicks: [.init(time: 1, x: 0.2, y: 0.3)],
            captions: [.init(start: 0, end: 2, text: "Contact user@example.test")])
        edit.capture = .init(shortcuts: [.init(start: 4, end: 5, text: "do not repeat")])
        XCTAssertEqual(GuidePlanner.steps(for: edit).map(\.text), [L("Click the highlighted control.")])
        edit.captions[0].text = "Hidden"
        edit.capture?.shortcuts[0].text = "\u{2318}C"
        edit.style.showCaptions = false
        edit.style.showShortcuts = false
        XCTAssertEqual(GuidePlanner.steps(for: edit).map(\.text), [L("Click the highlighted control.")])
    }

    func testImportedFootageSamplesEditedTimeAndHandlesEmptyTimeline() {
        var edit = Edit(source: source, duration: 30, cuts: [.init(start: 8, end: 14)])
        edit.speeds = [.init(start: 14, end: 30, rate: 2)]
        let steps = GuidePlanner.steps(for: edit)
        XCTAssertEqual(steps.map(\.time), [4, 22])
        XCTAssertEqual(steps.map { edit.outputTime(at: $0.time) }, [4, 12])
        edit.cuts = [.init(start: 0, end: 30)]
        XCTAssertTrue(GuidePlanner.steps(for: edit).isEmpty)
        XCTAssertEqual(GuidePlanner.steps(for: Edit(source: source, duration: 0.08)).map(\.time), [0.04])
    }

    func testLongGuidePreservesMarkersAndSpreadsClicksAcrossTheRecording() {
        var edit = Edit(
            source: source, duration: 105,
            clicks: (1...100).map { .init(time: Double($0), x: 0.4, y: 0.5) })
        edit.capture = .init(markers: [18.4, 54.1])
        let steps = GuidePlanner.steps(for: edit)
        XCTAssertEqual(steps.count, 40)
        XCTAssertEqual(steps.filter { $0.point == nil }.map(\.time), [18.4, 54.1])
        XCTAssertEqual(steps.map(\.time), steps.map(\.time).sorted())
        XCTAssertEqual(steps.first?.time, 0.94)
        XCTAssertEqual(steps.last?.time, 99.94)
        edit.capture?.markers = (0...100).map { Double($0) + 0.25 }
        XCTAssertEqual(GuidePlanner.steps(for: edit).count, 40)
        XCTAssertTrue(GuidePlanner.steps(for: edit).allSatisfy { $0.point == nil })
    }
}
