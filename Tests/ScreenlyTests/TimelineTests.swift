import XCTest

@testable import ScreenlyCore

final class TimelineTests: XCTestCase {
    let movie = URL(fileURLWithPath: "/example.mp4")

    func testOverlappingCutsAndTimeMapping() {
        let edit = Edit(
            source: movie, duration: 10,
            cuts: [
                .init(start: 7, end: 9), .init(start: -4, end: 2), .init(start: 6, end: 8),
                .init(start: 5, end: 4), .init(start: 9.5, end: 12),
            ])
        XCTAssertEqual(edit.kept, [.init(start: 2, end: 6), .init(start: 9, end: 9.5)])
        XCTAssertEqual(edit.outputDuration, 4.5)
        XCTAssertEqual(edit.sourceTime(at: 4), 9)
        XCTAssertEqual(edit.outputTime(at: 8), 4)
        XCTAssertEqual(edit.sourceTime(at: 22), 9.5)
        for t in stride(from: 0.0, to: 4.5, by: 0.03) {
            XCTAssertEqual(edit.outputTime(at: edit.sourceTime(at: t)), t, accuracy: 0.0001)
        }
    }

    func testTrimPreservesQuietClipAndRetimesCaptions() {
        var project = Project(
            edit: Edit(
                source: movie, duration: 12,
                captions: [
                    .init(start: 0, end: 1, text: "Outside"),
                    .init(start: 1, end: 3.123, text: "Hello"),
                    .init(start: 7, end: 11, text: "World"),
                ]))
        project.start = 2
        project.end = 10
        project.removePauses = true
        XCTAssertEqual(project.timeline(pauses: [.init(start: 0, end: 12)]).outputDuration, 8)
        let edit = project.timeline(pauses: [.init(start: 4, end: 6)])
        XCTAssertEqual(edit.outputDuration, 6)
        XCTAssertEqual(
            edit.subtitles, "1\n00:00:00,000 --> 00:00:01,123\nHello\n\n2\n00:00:03,000 --> 00:00:06,000\nWorld\n")
    }

    func testSaveAndRestore() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        var project = Project(edit: Edit(source: movie, duration: 13, clicks: [.init(time: 2, x: 0.1, y: 0.4)]))
        project.start = 1
        project.notes = "A short movie"
        try project.save(to: url)
        XCTAssertEqual(try Project.load(from: url, movie: movie, duration: 13), project)
        XCTAssertThrowsError(try Project.load(from: url, movie: movie, duration: 20))
    }
}
