import XCTest

@testable import ScreenlyCore

final class LibraryTests: XCTestCase {
    func testSearchTermsAcrossLanguagesAndFiling() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appending(path: String(repeating: "a", count: 64) + ".json")
        let url = dir.appending(path: "Walkthrough.mov")
        var project = Project(edit: Edit(source: url, duration: 5))
        project.activeLanguage = "en"
        project.guide = StepGuide(title: "Demo", steps: [GuideStep(time: 2, text: "Click Export")])
        project.edit.captions = [Caption(start: 0, end: 2, text: "Welcome")]
        project.saveLanguage()
        project.activeLanguage = "ja"
        project.notes = "Release"
        project.guide = nil
        project.edit.captions = []
        try project.save(to: file)
        let original = try Data(contentsOf: file)
        var filing = Filing()
        filing.favorite = true
        filing.update(collection: "  Sprint  ", tags: "Publish, publish,, UI \u{FF0C} Mac")
        try filing.save(for: file)
        let record = try XCTUnwrap(LibraryProject.recent(in: dir).first)
        XCTAssertEqual(record.filing.tags, ["Publish", "UI", "Mac"])
        XCTAssertTrue(record.filing.favorite)
        XCTAssertTrue(record.matches("sprint   RELEASE welcome Export Publish"))
        XCTAssertFalse(record.matches("Release next"))
        XCTAssertEqual(try Data(contentsOf: file), original)
    }

    func testFirstLaunchHasEmptyIndex() throws {
        let missing = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        XCTAssertTrue(try LibraryProject.recent(in: missing).isEmpty)
        XCTAssertEqual(Filing.read(for: missing), Filing())
    }
}
