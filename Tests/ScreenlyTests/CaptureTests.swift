import XCTest

@testable import ScreenlyCore

final class CaptureTests: XCTestCase {
    func testClampsLargeRetinaCanvasesAndKeepsEvenDimensions() {
        let sizes = [
            CGSize(width: 1728, height: 1117), CGSize(width: 8400, height: 4300),
            CGSize(width: 3650, height: 3650), CGSize(width: 331, height: 695),
        ]
        for size in sizes {
            let result = CaptureGeometry.outputSize(points: size, scale: 2)
            XCTAssertLessThanOrEqual(result.width * result.height, 3840 * 2160)
            XCTAssertLessThanOrEqual(max(result.width, result.height), 3840)
            XCTAssertTrue(Int(result.width).isMultiple(of: 2))
            XCTAssertTrue(Int(result.height).isMultiple(of: 2))
            XCTAssertEqual(result.width / result.height, size.width / size.height, accuracy: 0.002)
        }
        XCTAssertEqual(
            CaptureGeometry.outputSize(points: CGSize(width: 301, height: 159), scale: 1),
            CGSize(width: 300, height: 158))
    }

    func testClickCoordinatesOnSecondaryScreenAndResizedWindow() {
        let frame = CGRect(x: -1200, y: 100, width: 800, height: 400)
        let location = CGPoint(x: -1000, y: 100)
        XCTAssertEqual(CaptureGeometry.normalized(location, in: frame, output: frame.size), CGPoint(x: 0.25, y: 0))
        XCTAssertNil(CaptureGeometry.normalized(.zero, in: frame, output: frame.size))
        XCTAssertEqual(
            CaptureGeometry.normalized(location, in: frame, output: CGSize(width: 800, height: 800)),
            CGPoint(x: 0.25, y: 0.25))
    }

    @MainActor func testSystemStopKeepsFinalizedFileAndNotifiesOnce() async throws {
        let session = CaptureSession()
        var notices = 0
        session.onInterruption = { _ in notices += 1 }
        session.interrupt(CancellationError())
        let stop = Task { try await session.stop() }
        while !session.stopping { await Task.yield() }
        session.complete(.success(()))
        let clicks = try await stop.value
        XCTAssertTrue(clicks.isEmpty)
        XCTAssertEqual(notices, 1)
    }

    @MainActor func testRejectedOutputIsNeverPublished() async {
        let session = CaptureSession()
        session.complete(.failure(CocoaError(.fileWriteOutOfSpace)))
        session.complete(.success(()))
        do {
            _ = try await session.stop()
            XCTFail("A failed output must not be published.")
        } catch {
            XCTAssertEqual((error as? CocoaError)?.code, .fileWriteOutOfSpace)
        }
    }
}
