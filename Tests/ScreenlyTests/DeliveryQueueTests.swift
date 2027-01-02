import XCTest

@testable import Screenly
@testable import ScreenlyCore

final class DeliveryQueueTests: XCTestCase {
    private let files = FileManager.default
    private let directory = FileManager.default.temporaryDirectory.appending(
        path: UUID().uuidString, directoryHint: .isDirectory)

    private var store: RenderQueueStore { .init(directory: directory.appending(path: "Queue")) }

    override func setUpWithError() throws {
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try files.removeItem(at: directory)
    }

    private func request(_ ext: String = "srt") -> RenderDelivery {
        let source = directory.appending(path: "Demo.mov")
        var edit = Edit(source: source, duration: 10, captions: [.init(start: 3, end: 4, text: "Saved version")])
        edit.cuts = [.init(start: 0, end: 2)]
        return RenderDelivery(
            edit: edit, ext: ext, url: directory.appending(path: "Demo." + ext),
            options: .init(longEdge: 1920, frameRate: 60))
    }

    func testRestoreIsPassiveAndKeepsSavedEditAndOptions() async throws {
        let entry = request()
        XCTAssertTrue(try store.restore(RenderDelivery.self).isEmpty)
        try store.save([entry])
        let saved = try XCTUnwrap(store.restore(RenderDelivery.self).first)
        XCTAssertFalse(files.fileExists(atPath: entry.url.path))
        XCTAssertEqual(saved.id, entry.id)
        XCTAssertEqual(saved.options, entry.options)
        XCTAssertEqual(saved.edit, entry.edit)
        let attributes = try files.attributesOfItem(atPath: store.directory.path)
        XCTAssertEqual((attributes[.posixPermissions] as? NSNumber)?.intValue, 0o700)
        try await saved.write { _ in }
        let output = try String(contentsOf: entry.url, encoding: .utf8)
        XCTAssertTrue(output.contains("00:00:01,000 --> 00:00:02,000"))
        XCTAssertTrue(output.contains("Saved version"))
        try store.save([RenderDelivery]())
        XCTAssertTrue(try store.restore(RenderDelivery.self).isEmpty)
        XCTAssertTrue(try files.contentsOfDirectory(atPath: store.directory.path).isEmpty)
    }

    func testChangedDestinationIsPreservedAcrossRestoreAndRetry() async throws {
        let entry = request()
        try store.save([entry])
        try Data("Newer file".utf8).write(to: entry.url)
        let restored = try XCTUnwrap(store.restore(RenderDelivery.self).first)
        do {
            try await restored.write { _ in }
            XCTFail("A newer destination must remain intact.")
        } catch {
            XCTAssertEqual((error as? CocoaError)?.code, .fileWriteFileExists)
        }
        let alternate = directory.appending(path: "Copy.srt")
        try await restored.redirected(to: alternate).write { _ in }
        XCTAssertEqual(try String(contentsOf: entry.url, encoding: .utf8), "Newer file")
        XCTAssertTrue(try String(contentsOf: alternate, encoding: .utf8).contains("Saved version"))
    }

    func testReplacementWithSameTimestampInvalidatesMediaEvenAfterRedirect() throws {
        let url = directory.appending(path: "Demo.mov")
        let date = Date(timeIntervalSince1970: 5000)
        try Data("First".utf8).write(to: url)
        try files.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
        try store.save([request("mp4")])
        let saved = try XCTUnwrap(store.restore(RenderDelivery.self).first)
        XCTAssertNoThrow(try saved.checkInputs())
        try Data("Other".utf8).write(to: url, options: .atomic)
        try files.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
        let replacement = saved.redirected(to: directory.appending(path: "New.mp4"))
        XCTAssertThrowsError(try replacement.checkInputs())
        XCTAssertFalse(files.fileExists(atPath: replacement.url.path))
    }

    func testUnsupportedDestinationsAndMalformedStorage() throws {
        let entry = request()
        XCTAssertFalse(RenderDelivery.valid([entry, entry.redirected(to: directory.appending(path: "Other.srt"))]))
        XCTAssertFalse(RenderDelivery.valid([request("unknown")]))
        XCTAssertFalse(RenderDelivery.valid([entry.redirected(to: directory.appending(path: "Demo.txt"))]))
        try store.save([entry])
        let file = try XCTUnwrap(files.contentsOfDirectory(at: store.directory, includingPropertiesForKeys: nil).first)
        try Data("partial snapshot".utf8).write(to: file)
        XCTAssertThrowsError(try store.restore(RenderDelivery.self))
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "partial snapshot")
    }

    func testEstimatesWaitForStableProgress() {
        XCTAssertNil(RenderTiming.remaining(progress: .nan, elapsed: 10))
        XCTAssertNil(RenderTiming.remaining(progress: 0.01, elapsed: 10))
        XCTAssertNil(RenderTiming.remaining(progress: 0.5, elapsed: 0.1))
        XCTAssertEqual(RenderTiming.remaining(progress: 0.25, elapsed: 10), 30)
        XCTAssertNil(RenderTiming.remaining(progress: 1, elapsed: 10))
    }
}
