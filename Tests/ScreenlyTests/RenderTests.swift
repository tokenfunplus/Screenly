import CoreImage
import XCTest

@testable import ScreenlyCore

final class RenderTests: XCTestCase {
    private let movie = URL(fileURLWithPath: "/example.mp4")

    func testCursorInterpolationFadesAndStopsAtSplices() throws {
        var edit = Edit(
            source: movie, duration: 5,
            motion: [
                .init(time: 0.1, x: 0, y: 1), .init(time: 0.2, x: 1, y: 0),
                .init(time: 1.99, x: 0.8, y: 0.6), .init(time: 2.5, x: 0.7, y: 1),
                .init(time: 3.05, x: 0.2, y: 0.3),
            ], cuts: [.init(start: 2, end: 3)])
        let scene = RenderScene(edit)
        XCTAssertNil(scene.pointer(at: 0))
        XCTAssertEqual(try XCTUnwrap(scene.pointer(at: 0.15)).x, 0.5, accuracy: 0.001)
        XCTAssertNil(scene.pointer(at: 0.9))
        XCTAssertNil(scene.pointer(at: 2.01))
        XCTAssertEqual(try XCTUnwrap(scene.pointer(at: 2.1)).x, 0.2)
        edit.style.showHalo = false
        XCTAssertNil(RenderScene(edit).pointer(at: 2.1))
    }

    func testCameraUsesVisibleClicksOnEditedTimeline() {
        var edit = Edit(
            source: movie, duration: 12,
            clicks: [.init(time: 3, x: 0, y: 1), .init(time: 8, x: 1, y: 0)],
            cuts: [.init(start: 1, end: 6)])
        let scene = RenderScene(edit)
        XCTAssertEqual(scene.camera(at: 1).zoom, 1)
        let approaching = scene.camera(at: 2.8)
        XCTAssertGreaterThan(approaching.zoom, 1)
        XCTAssertLessThan(approaching.zoom, edit.style.zoom)
        let peak = scene.camera(at: 3.35)
        XCTAssertEqual(peak.zoom, edit.style.zoom)
        XCTAssertEqual(peak.focus, CGPoint(x: 1, y: 1))
        XCTAssertEqual(scene.camera(at: 5.5).zoom, 1)
        edit.style.zoom = 1
        XCTAssertEqual(RenderScene(edit).camera(at: 3.35).zoom, 1)
    }

    func testBackgroundAndCaptionPixelsRespectCutsAndVisibility() throws {
        let canvas = CGRect(x: 0, y: 0, width: 640, height: 360)
        let red = CIImage(color: .red).cropped(to: canvas)
        let context = CIContext(options: [.useSoftwareRenderer: true])
        try XCTSkipIf(
            context.createCGImage(red, from: canvas) == nil,
            "This environment cannot render a Core Image frame.")
        var edit = Edit(
            source: movie, duration: 6, captions: [.init(start: 3, end: 4, text: "Sample")],
            cuts: [.init(start: 0, end: 2)])
        func pixels(_ scene: RenderScene, at time: Double) -> [UInt8] {
            let image = scene.frame(red, size: canvas.size, time: time)
            XCTAssertEqual(image.extent, canvas)
            var bytes = [UInt8](repeating: 0, count: 640 * 360 * 4)
            context.render(
                image, toBitmap: &bytes, rowBytes: 640 * 4, bounds: canvas,
                format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
            return bytes
        }
        let scene = RenderScene(edit)
        let plain = pixels(scene, at: 0.5)
        XCTAssertGreaterThan(plain[2], 80)
        XCTAssertEqual(plain[(180 * 640 + 320) * 4], 255)
        XCTAssertFalse(pixels(scene, at: 1.2) == plain)
        XCTAssertTrue(pixels(scene, at: 2.1) == plain)
        edit.style.showCaptions = false
        XCTAssertTrue(pixels(RenderScene(edit), at: 1.2) == plain)
        edit.style.backdrop = .none
        XCTAssertEqual(pixels(RenderScene(edit), at: 1.2).first, 255)
    }

    func testLongGIFIsRejectedBeforeOpeningSource() async {
        let output = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".gif")
        do {
            try await Renderer.export(Edit(source: movie, duration: 31), to: output) { _ in }
            XCTFail("Expected a GIF duration limit.")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("30 seconds"))
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: output.path))
    }

    func testExistingDestinationRemainsUntouched() async throws {
        let output = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
        defer { try? FileManager.default.removeItem(at: output) }
        let data = Data("do not overwrite".utf8)
        try data.write(to: output)
        do {
            try await Renderer.export(Edit(source: movie, duration: 1), to: output) { _ in }
            XCTFail("Expected an existing file error.")
        } catch let error as CocoaError {
            XCTAssertEqual(error.code, .fileWriteFileExists)
        }
        XCTAssertEqual(try Data(contentsOf: output), data)
    }
}
