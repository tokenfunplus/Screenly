import XCTest

@testable import Screenly
@testable import ScreenlyCore

final class TutorialEngineTests: XCTestCase {
    private func project() -> Project {
        let edit = Edit(source: URL(fileURLWithPath: "/demo.mov"), duration: 14)
        var project = Project(edit: edit)
        project.activeLanguage = "en"
        project.guide = StepGuide(
            title: "Upload",
            steps: [
                GuideStep(time: 3, point: .init(x: 0.25, y: 0.3), text: "Open."),
                GuideStep(time: 8, point: .init(x: 0.25, y: 0.7), text: "Select."),
                GuideStep(time: 12, text: "Confirm."),
            ])
        return project
    }

    func testMultiTitleResponsesDoNotBecomeExportNames() throws {
        XCTAssertEqual(
            try GuideDraft.cleanTitle(
                "Here are some options:\n* Add captions\n* Edit clips", fallback: "Fallback", terms: []), "Add captions"
        )
        XCTAssertEqual(
            try GuideDraft.cleanTitle("Here are some options: * a * b", fallback: "Fallback", terms: []), "Fallback")
        XCTAssertThrowsError(try GuideDraft.cleanTitle("private", fallback: "Fallback", terms: ["private"]))
    }

    func testScriptAtClickBoundaryDoesNotUseRemovedSteps() throws {
        var p = project()
        p.manualCuts = [TimeSpan(start: 6, end: 9)]
        try p.useStepScript(p.timeline(pauses: []))
        XCTAssertEqual(p.edit.captions.map(\.text), ["Open.", "Confirm."])
        XCTAssertLessThanOrEqual(p.edit.captions[0].end, 6)
        XCTAssertGreaterThanOrEqual(p.edit.captions[1].start, 9)
        var full = project()
        try full.useStepScript(full.edit)
        XCTAssertEqual(full.edit.captions[0].end, 3.2, accuracy: 0.01)
        XCTAssertEqual(full.edit.captions[1].start, full.edit.captions[0].end)
    }
    func testVersionRoundTripAndSharedMasksAndStyle() throws {
        var p = project()
        p.notes = "A"
        p.edit.speeds = [SpeedRange(start: 0, end: 6, rate: 0.75)]
        try p.useStepScript(p.edit)
        let first = TutorialLanguage(p)
        p.saveLanguage()
        p.activeLanguage = "ja"
        p.edit.speeds = nil
        p.guide?.title = "B"
        p.edit.captions[0].text = "B"
        p.edit.style.openingTitle = "Brand"
        p.notes = "B"
        let second = TutorialLanguage(p)
        p.activateLanguage("en")
        XCTAssertEqual(TutorialLanguage(p), first)
        XCTAssertEqual(p.edit.style.openingTitle, "Brand")
        XCTAssertEqual(p.availableLanguages, ["en", "ja"])
        p = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(p))
        p.activateLanguage("ja")
        XCTAssertEqual(TutorialLanguage(p), second)
        XCTAssertNil(p.languages?["ja"])
        let before = p
        p.activateLanguage("../../invalid")
        XCTAssertEqual(before, p)
    }
    func testSpeedReplacementUsesSourceTimeAndKeepsSurroundingRates() {
        var edit = project().edit
        edit.cuts = [.init(start: 1, end: 2)]
        edit.setRate(2, in: .init(start: 0, end: 10))
        edit.setRate(0.5, in: .init(start: 3, end: 5))
        XCTAssertEqual(edit.speeds?.map(\.rate), [2, 0.5, 2])
        XCTAssertEqual(edit.outputTime(at: 5), 5, accuracy: 0.01)
        XCTAssertEqual(edit.sourceTime(at: 3), 4, accuracy: 0.01)
    }
    func testTitleMaskReview() {
        var edit = project().edit
        edit.style.openingTitle = "secret"
        edit.style.closingTitle = "demo@example.test"
        let report = PrivacyReview(edit: edit, masks: [], terms: ["secret"], audio: [], status: .none)
        XCTAssertEqual(report.items.count, 2)
    }
}
