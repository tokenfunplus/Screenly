import CoreImage
import Foundation
import XCTest

@testable import ScreenlyCore

final class GuideDemoTests: XCTestCase {
    func testViewportRetainsEdgeBranchesAndNormalizesEditedPoints() throws {
        var step = GuideStep(time: 1, point: CGPoint(x: 0.99, y: 0.99), text: "Menu")
        step.cropZoom = 2
        XCTAssertEqual(step.viewport, CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5))
        let origin = CGPoint(x: 0.64, y: 0.81)
        XCTAssertEqual(step.sourcePoint(step.displayPoint(origin)), origin)
        step.branches = [GuideHotspot(point: CGPoint(x: 0.02, y: 0.3), destination: UUID())]
        XCTAssertEqual(step.viewport, CGRect(x: 0, y: 0, width: 1, height: 1))
        XCTAssertTrue(step.isValid(duration: 2))
        step.cropZoom = Double.nan
        XCTAssertFalse(step.isValid(duration: 2))
        step.cropZoom = nil
        step.branches?[0].point.x = .infinity
        XCTAssertFalse(step.isValid(duration: 2))
    }

    func testReorderMergeRemovalAndTrimPreserveOnlyNavigableDestinations() throws {
        var first = GuideStep(time: 0.2, point: CGPoint(x: 0.3, y: 0.7), text: "Pick")
        let second = GuideStep(time: 1.5, text: "Save")
        let third = GuideStep(time: 2.5, text: "Share")
        first.destination = third.id
        first.branches = [GuideHotspot(point: CGPoint(x: 0.4, y: 0.8), destination: second.id)]
        var guide = StepGuide(title: "Export", steps: [first, second, third])
        let edit = Edit(source: URL(fileURLWithPath: "/sample.mov"), duration: 3, cuts: [.init(start: 1, end: 2)])
        var visible = guide.visible(in: edit)
        XCTAssertEqual(visible.steps[0].targets(in: visible.steps).map(\.destination), [third.id])
        guide.swap(second.id, with: third.id)
        XCTAssertEqual(guide.steps[0].targets(in: guide.steps).map(\.destination), [third.id, second.id])
        guide.merge(third.id, with: second.id)
        XCTAssertEqual(guide.steps.count, 2)
        XCTAssertEqual(guide.steps[1].text, "Share Save")
        XCTAssertEqual(guide.steps[0].branches?.first?.destination, third.id)
        guide.remove(third.id)
        visible = guide.visible(in: edit)
        XCTAssertTrue(visible.steps[0].targets(in: visible.steps).isEmpty)
        XCTAssertNil(visible.steps[0].destination)
    }

    func testLegacyGuideStepDecodesWithDefaultLayout() throws {
        let json = #"{"id":"3A296B15-B8D9-4CDB-BCFA-06478D34EC9F","time":0,"text":"Select"}"#
        let step = try JSONDecoder().decode(GuideStep.self, from: Data(json.utf8))
        XCTAssertEqual(step.viewport.size, CGSize(width: 1, height: 1))
        XCTAssertNil(step.branches)
        XCTAssertNil(step.needsReview)
    }
}

extension RenderExportTests {
    func testOfflineDemoEscapesContentAndExcludesCutFrames() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("demo.mov")
        try await writeSource(to: source, using: RenderScene.context)
        var edit = Edit(source: source, duration: 1.2, cuts: [.init(start: 0.4, end: 0.8)])
        edit.masks = [.init(start: 0, end: 1.2, x: 0, y: 0, width: 1, height: 1)]
        var first = GuideStep(
            time: 0.2, point: CGPoint(x: 0.25, y: 0.25), text: "Click </text> & <script>example</script>.")
        first.cropZoom = 2
        first.marker = .number
        let deleted = GuideStep(time: 0.6, text: "Never include me")
        let final = GuideStep(time: 0.9, text: "Done")
        first.branches = [GuideHotspot(point: CGPoint(x: 0.3, y: 0.2), destination: deleted.id)]
        var guide = StepGuide(title: "A & B", steps: [first, deleted, final])
        let output = root.appendingPathComponent("demo.svg")
        try await GuideExport.write(guide, edit: edit, format: .interactive, to: output) { _ in }
        let svg = try String(contentsOf: output, encoding: .utf8)
        XCTAssertFalse(svg.contains("Never include me"))
        XCTAssertFalse(svg.contains(source.path))
        XCTAssertTrue(svg.contains("A &amp; B"))
        XCTAssertTrue(svg.contains("&lt;script&gt;example&lt;/script&gt;"))
        XCTAssertEqual(svg.components(separatedBy: "<script>").count, 2)
        XCTAssertEqual(svg.components(separatedBy: "data-target=\"1\"").count, 2)
        XCTAssertFalse(svg.contains("data-target=\"2\""))
        let images = svg.components(separatedBy: "data:image/png;base64,").dropFirst()
        XCTAssertEqual(images.count, 2)
        let data = try XCTUnwrap(Data(base64Encoded: String(try XCTUnwrap(images.first).prefix(while: { $0 != "\"" }))))
        let image = try XCTUnwrap(CIImage(data: data))
        var pixel = [UInt8](repeating: 255, count: 4)
        RenderScene.context.render(
            image, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 5, y: 5, width: 1, height: 1),
            format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
        XCTAssertEqual(Array(pixel.prefix(3)), [0, 0, 0])
        guide.useBrand = true
        edit.style.brand = "demo@example.test"
        do {
            try await GuideExport.write(
                guide, edit: edit, format: .interactive, to: root.appendingPathComponent("private.svg")
            ) { _ in }
            XCTFail("Expected rejection of private brand text")
        } catch CreativeIssue.invalid {}
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("private.svg").path))
    }
}
