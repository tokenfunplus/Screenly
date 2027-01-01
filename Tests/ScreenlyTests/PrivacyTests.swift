import CoreImage
import XCTest

@testable import ScreenlyCore

final class PrivacyTests: XCTestCase {
    private let frame = CGRect(x: 0, y: 0, width: 400, height: 200)

    func testEffectRoundTripAndConservativeLegacyDefault() throws {
        let text = FrameReview.mask(
            rect: CGRect(x: 0.25, y: 0.45, width: 0.5, height: 0.1),
            seconds: 2, interval: 0.8, duration: 4)
        XCTAssertEqual(text.effect, .gaussian)
        XCTAssertEqual(try JSONDecoder().decode(PrivacyMask.self, from: JSONEncoder().encode(text)), text)
        let old = Data(#"{"start":1,"end":3,"x":0.25,"y":0.44,"width":0.5,"height":0.12}"#.utf8)
        let imported = try JSONDecoder().decode(PrivacyMask.self, from: old)
        XCTAssertEqual(imported.effect ?? .solid, .solid)
    }

    func testFirstFrameAfterFractionalCutsUsesIncomingMaskTime() {
        let edit = Edit(
            source: URL(fileURLWithPath: "/synthetic.mov"), duration: 4,
            cuts: [.init(start: 0.1, end: 0.2), .init(start: 0.4, end: 2)])
        let scene = RenderScene(edit)
        XCTAssertLessThan(scene.sourceTime(at: 8.0 / 30), 0.4)
        XCTAssertEqual(scene.sourceTime(at: 9.0 / 30), 2)
        XCTAssertEqual(scene.sourceTime(at: 10.0 / 30), 2 + 1.0 / 30, accuracy: 0.00001)
    }

    func testMaskFollowsExtendedLastFramesWithoutRetimingCaptions() throws {
        let context = CIContext()
        let source = CIImage(color: .white).cropped(to: frame)
        try XCTSkipIf(context.createCGImage(source, from: frame) == nil, "Core Image is unavailable.")
        var edit = Edit(source: URL(fileURLWithPath: "/synthetic.mov"), duration: 3.08)
        edit.style.backdrop = .none
        edit.style.inset = 0
        edit.masks = [PrivacyMask(start: 2.92, end: 3, x: 0.25, y: 0.25, width: 0.5, height: 0.5)]
        let last = try XCTUnwrap(edit.playbackRanges.last)
        let tail = try XCTUnwrap(Renderer.videoTail(last: last, videoEnd: 3))
        let scene = RenderScene(edit, videoTail: tail)
        func brightness(at second: Double) -> UInt8 {
            let rendered = scene.frame(source, size: frame.size, time: second)
            var pixel = [UInt8](repeating: 0, count: 4)
            context.render(
                rendered, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 200, y: 100, width: 1, height: 1),
                format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
            return pixel[0]
        }
        XCTAssertEqual(brightness(at: 2.8), 255)
        XCTAssertEqual(brightness(at: 3.06), 0)
        XCTAssertEqual(scene.sourceTime(at: 3.06), 3.06, accuracy: 0.00001)
    }

    func testTallDeliveryProtectsBothOverviewAndDetail() throws {
        let context = CIContext()
        let source = CIImage(color: .white).cropped(to: frame)
        try XCTSkipIf(context.createCGImage(source, from: frame) == nil, "Core Image is unavailable.")
        var edit = Edit(source: URL(fileURLWithPath: "/synthetic.mov"), duration: 4)
        edit.masks = [PrivacyMask(start: 1, end: 3, x: 0.25, y: 0.25, width: 0.5, height: 0.5)]
        let scene = RenderScene(DeliveryPlatform.shorts.version(of: edit))
        func brightness(_ y: Int, at time: Double) -> UInt8 {
            let rendered = scene.frame(source, size: CGSize(width: 360, height: 640), time: time)
            var pixel = [UInt8](repeating: 0, count: 4)
            context.render(
                rendered, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 180, y: y, width: 1, height: 1),
                format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
            return pixel[0]
        }
        for y in [520, 230] {
            XCTAssertEqual(brightness(y, at: 0.5), 255)
            XCTAssertEqual(brightness(y, at: 2), 0)
        }
    }

    func testGaussianSmoothsDetailsAndPreservesSurroundings() throws {
        let context = CIContext()
        var source = CIImage(color: .black).cropped(to: frame)
        for x in stride(from: 100, to: 300, by: 8) {
            let stripe = CIImage(color: .white).cropped(to: CGRect(x: x, y: 90, width: 4, height: 20))
            source = stripe.composited(over: source)
        }
        try XCTSkipIf(context.createCGImage(source, from: frame) == nil, "Core Image is unavailable.")
        func sample(_ result: CIImage, _ x: Int) -> Int {
            var pixel = [UInt8](repeating: 0, count: 4)
            context.render(
                result, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: x, y: 100, width: 1, height: 1),
                format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
            return Int(pixel[0])
        }
        var edit = Edit(source: URL(fileURLWithPath: "/synthetic.mov"), duration: 4)
        edit.style.backdrop = .none
        edit.style.inset = 0
        let text = PrivacyMask(start: 1, end: 3, x: 0.25, y: 0.44, width: 0.5, height: 0.12, effect: .gaussian)
        edit.masks = [text]
        let scene = RenderScene(edit)
        let before = scene.frame(source, size: frame.size, time: 0.5)
        let result = scene.frame(source, size: frame.size, time: 1.5)
        XCTAssertGreaterThan(abs(sample(before, 197) - sample(before, 201)), 190)
        XCTAssertLessThan(abs(sample(result, 197) - sample(result, 201)), 12)
        XCTAssertGreaterThan(sample(result, 197), 12)
        XCTAssertEqual(sample(result, 20), sample(before, 20))
        var solid = text
        solid.effect = .solid
        solid.x = 0.46
        solid.width = 0.08
        edit.masks = [solid, text]
        let covered = RenderScene(edit).frame(source, size: frame.size, time: 2)
        XCTAssertEqual(sample(covered, 197), 0)
    }
}
