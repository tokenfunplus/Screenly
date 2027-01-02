import CoreImage
import XCTest

@testable import Screenly
@testable import ScreenlyCore

final class CaptureEnhancementTests: XCTestCase {
    private func edit() -> Edit {
        var edit = Edit(
            source: URL(fileURLWithPath: "/synthetic.mp4"), duration: 6,
            clicks: [.init(time: 2.1, x: 0.6, y: 0.5)],
            motion: [
                .init(time: 0.2, x: 0.5, y: 0.5), .init(time: 2.05, x: 0.4, y: 0.5), .init(time: 2.1, x: 0.6, y: 0.5),
                .init(time: 2.16, x: 0.7, y: 0.5),
            ])
        edit.capture = CaptureMetadata()
        edit.capture?.independentCursor = true
        edit.style.showHalo = false
        edit.style.cursor = CursorStyle()
        return edit
    }

    func testEditableCursorRetainsClickAnchorsAndDisappearsOnExit() throws {
        var source = edit()
        let samples = source.motion
        let filtered = CursorPath.smoothed(samples, clicks: source.clicks, strength: 1)
        XCTAssertEqual(filtered[2], samples[2])
        XCTAssertNotEqual(CursorPath.smoothed(samples, clicks: [], strength: 1)[2], samples[2])
        for index in 0...20 {
            let point = CursorPath.interpolate(samples, index: 1, at: Double(index) / 20, strength: 1)
            XCTAssertTrue((0.4...0.6).contains(point.x))
        }
        let scene = RenderScene(source)
        XCTAssertNil(scene.pointer(at: 1.8))
        XCTAssertEqual(try XCTUnwrap(scene.pointer(at: 2.1)).x, 0.6, accuracy: 0.0001)
        source.style.cursor?.hideIdle = false
        source.motion.append(.init(time: 5, x: -1, y: -1))
        XCTAssertNotNil(RenderScene(source).pointer(at: 4.8))
        XCTAssertNil(RenderScene(source).pointer(at: 5.01))
        source.capture?.independentCursor = nil
        XCTAssertNil(RenderScene(source).pointer(at: 2.1))
    }

    func testCursorAndScrollFollowTrimAndSpeedWithoutCrossingCuts() throws {
        var source = edit()
        source.cuts = [.init(start: 0.8, end: 2)]
        source.speeds = [.init(start: 2, end: 4, rate: 2)]
        source.style.cursor?.hideIdle = false
        let time = source.outputTime(at: 2.1)
        let scene = RenderScene(source)
        XCTAssertNil(scene.pointer(at: 0.81))
        XCTAssertEqual(try XCTUnwrap(scene.pointer(at: time)).x, 0.6, accuracy: 0.001)
        source.capture?.interactions = [.init(time: 1.9, kind: .scroll, x: 0.5, y: 0.5)]
        XCTAssertEqual(RenderScene(source).camera(at: time).zoom, scene.camera(at: time).zoom)
        source.capture?.interactions = [.init(time: 2.1, kind: .scroll, x: 0.5, y: 0.5)]
        XCTAssertLessThan(RenderScene(source).camera(at: time).zoom, scene.camera(at: time).zoom)
        let encoded = try JSONEncoder().encode(source)
        XCTAssertEqual(try JSONDecoder().decode(Edit.self, from: encoded), source)
    }

    func testTypingFocusKeepsFrameStableBetweenCaretSamples() {
        var source = edit()
        source.clicks = []
        source.capture?.focus = [.init(time: 1, x: 0.6, y: 0.6)]
        XCTAssertEqual(RenderScene(source).camera(at: 3.5).zoom, 1)
        source.capture?.interactions = [.init(time: 1, kind: .typingFocus, x: 0.6, y: 0.6)]
        XCTAssertEqual(RenderScene(source).camera(at: 3.5).zoom, source.style.zoom)
        XCTAssertEqual(RenderScene(source).camera(at: 5.8).zoom, 1)
    }

    func testMagnifierSamplesMaskedPixelsAndPreservesCanvas() throws {
        var source = edit()
        source.style.backdrop = .none
        source.style.zoom = 1
        source.style.cursor?.magnify = true
        source.style.cursor?.shape = .hidden
        source.masks = [.init(start: 0, end: 6, x: 0.45, y: 0.45, width: 0.1, height: 0.1, effect: .solid)]
        let bounds = CGRect(x: 0, y: 0, width: 400, height: 300)
        let image = CIImage(color: .red).cropped(to: bounds)
        let output = RenderScene(source).frame(image, size: bounds.size, time: 0.21)
        XCTAssertEqual(output.extent, bounds)
        let context = CIContext(options: [.useSoftwareRenderer: true])
        try XCTSkipIf(context.createCGImage(output, from: bounds) == nil, "Core Image unavailable.")
        func red(_ x: Int) -> UInt8 {
            var pixel = [UInt8](repeating: 0, count: 4)
            context.render(
                output, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: x, y: 150, width: 1, height: 1),
                format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
            return pixel[0]
        }
        XCTAssertLessThan(red(227), 50)
        XCTAssertGreaterThan(red(251), 180)
    }

    func testPromptPausesInSilenceAndTracksCadence() {
        var pace = PromptPace()
        for tick in 0...20 {
            pace.tick(at: Double(tick) * 0.1, meter: 0, wordsPerMinute: 120)
        }
        XCTAssertEqual(pace.units, 0)
        for tick in 21...40 {
            pace.tick(at: Double(tick) * 0.1, meter: tick.isMultiple(of: 2) ? 0.8 : 0.2, wordsPerMinute: 120)
        }
        XCTAssertGreaterThan(pace.rate, 1)
        let spoken = pace.units
        for tick in 41...80 { pace.tick(at: Double(tick) * 0.1, meter: 0, wordsPerMinute: 120) }
        XCTAssertLessThan(pace.units - spoken, 1.5)
        var timed = PromptPace()
        for tick in 0...10 { timed.tick(at: Double(tick) * 0.1, meter: nil, wordsPerMinute: 120) }
        XCTAssertEqual(timed.units, 2, accuracy: 0.001)
        XCTAssertEqual(PromptCue.split("Open.\nSave!\u{30c6}\u{30b9}\u{30c8}\u{3002}").count, 3)
    }
}
