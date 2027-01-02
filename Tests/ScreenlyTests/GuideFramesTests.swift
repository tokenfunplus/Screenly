import CoreImage
import XCTest

@testable import ScreenlyCore

private func red(_ image: CIImage, _ x: Int, _ y: Int) -> Int {
    var pixel = [UInt8](repeating: 0, count: 4)
    RenderScene.context.render(
        image, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: x, y: y, width: 1, height: 1),
        format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
    return Int(pixel[0])
}

final class GuideFramesTests: XCTestCase {
    let bounds = CGRect(x: 0, y: 0, width: 400, height: 200)
    let source = URL(fileURLWithPath: "/synthetic.mov")

    func testGuideProtectsDetectedAndCustomTextAndRecordedBlur() throws {
        var stripes = CIImage(color: .black).cropped(to: bounds)
        for x in stride(from: 0, to: 400, by: 8) {
            let stripe = CIImage(color: .white).cropped(to: CGRect(x: x, y: 0, width: 4, height: 200))
            stripes = stripe.composited(over: stripes)
        }
        try XCTSkipIf(RenderScene.context.createCGImage(stripes, from: bounds) == nil, "Core Image is unavailable.")
        var edit = Edit(source: source, duration: 2)
        edit.capture = CaptureMetadata(drawings: [
            .init(kind: .blur, points: [.init(x: 0.5, y: 0.1), .init(x: 0.7, y: 0.4)], start: 0.9, end: 1)
        ])
        let image = GuideFrames.protect(
            stripes, edit: edit, requested: 1, sampled: 0.99,
            boxes: [
                (CGRect(x: 0.02, y: 0.7, width: 0.18, height: 0.1), "demo@example.test"),
                (CGRect(x: 0.26, y: 0.7, width: 0.18, height: 0.1), "Private Project"),
                (CGRect(x: 0.8, y: 0.7, width: 0.18, height: 0.1), "Public"),
            ], terms: ["private"])
        for x in [41, 137, 241] {
            XCTAssertLessThan(abs(red(image, x, 150) - red(image, x + 4, 150)), 12)
            XCTAssertGreaterThan(red(image, x, 150), 15)
            XCTAssertGreaterThan(abs(red(image, x, 50) - red(image, x + 4, 50)), 200)
        }
        XCTAssertGreaterThan(abs(red(image, 353, 150) - red(image, 357, 150)), 200)
    }

    func testGuideProtectsBothEndsOfTrackedMovementAcrossSampleBoundary() throws {
        var edit = Edit(source: source, duration: 4)
        var mask = PrivacyMask(start: 0, end: 2, x: 0.1, y: 0.1, width: 0.2, height: 0.2)
        mask.path = [.init(time: 0, rect: mask.box), .init(time: 1, rect: mask.box.offsetBy(dx: 0.45, dy: 0))]
        edit.masks = [mask, .init(start: 1, end: 1.1, x: 0.4, y: 0.7, width: 0.2, height: 0.2)]
        let image = GuideFrames.protect(
            CIImage(color: .white).cropped(to: bounds), edit: edit, requested: 1, sampled: 0.98,
            boxes: [(CGRect(x: 0, y: 0.7, width: 0.9, height: 0.2), "demo@example.test")], terms: [])
        XCTAssertEqual(red(image, 80, 160), 0)
        XCTAssertEqual(red(image, 260, 160), 0)
        XCTAssertEqual(red(image, 200, 40), 0)
        XCTAssertEqual(red(image, 80, 40), 255)
    }

    func testGuideRejectsRemovedOrInvalidFramesBeforeOpeningMedia() async throws {
        let edit = Edit(source: source, duration: 4, cuts: [.init(start: 1, end: 3)])
        let frames = GuideFrames(edit: edit)
        for time in [-0.1, 1, 2.9, 4, .nan] {
            do {
                _ = try await frames.png(for: GuideStep(time: time, text: ""))
                XCTFail("A removed frame cannot be exported.")
            } catch RenderError.noVideo {}
        }
    }
}

extension RenderExportTests {
    func testGuideUsesSourceTimeAndTopLeftClickOnProtectedPNG() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = folder.appendingPathComponent("guide.mov")
        try await writeSource(to: source, using: RenderScene.context)
        var edit = Edit(source: source, duration: 1.2, cuts: [.init(start: 0, end: 0.4)])
        edit.masks = [.init(start: 0.8, end: 1.2, x: 0.15, y: 0.1, width: 0.2, height: 0.3)]
        let step = GuideStep(time: 0.8, point: CGPoint(x: 0.75, y: 0.25), text: "Select")
        let frames = GuideFrames(edit: edit, edge: 320)
        let plain = try await frames.png(for: step, annotated: false)
        let marked = try await frames.png(for: step)
        let baseline = try XCTUnwrap(CIImage(data: plain))
        let annotated = try XCTUnwrap(CIImage(data: marked))
        XCTAssertEqual(annotated.extent.size, CGSize(width: 320, height: 180))
        XCTAssertLessThan(red(baseline, 246, 135), 40)
        XCTAssertGreaterThan(red(annotated, 246, 135), 160)
        XCTAssertLessThan(red(annotated, 246, 45), 40)
        for image in [baseline, annotated] {
            var center = [UInt8](repeating: 0, count: 4)
            RenderScene.context.render(
                image, toBitmap: &center, rowBytes: 4, bounds: CGRect(x: 80, y: 135, width: 1, height: 1),
                format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
            XCTAssertEqual(Array(center.prefix(3)), [0, 0, 0])
        }
    }
}
