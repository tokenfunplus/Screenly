import CoreImage
import PDFKit
import XCTest

@testable import ScreenlyCore

extension RenderExportTests {
    func testGuideExportsVisibleStepsInManualOrderWithEditedTimeAndMasks() async throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: root) }
        let source = root.appendingPathComponent("guide.mov")
        try await writeSource(to: source, using: RenderScene.context)
        var edit = Edit(source: source, duration: 1.2, cuts: [.init(start: 0.4, end: 0.8)])
        edit.speeds = [.init(start: 0, end: 0.4, rate: 2)]
        edit.masks = [.init(start: 0.8, end: 1.2, x: 0.25, y: 0.2, width: 0.5, height: 0.6)]
        let guide = StepGuide(
            title: "New [Draft]\nGuide",
            steps: [
                .init(time: 0.8, text: "First action \u{65E5}\u{672C}\u{8A9E}"),
                .init(time: 0.4, text: "Hidden action"),
                .init(time: 0, text: "Last action\n![image](remote) <img>"),
            ])
        let folder = root.appendingPathComponent("guide")
        try await GuideExport.write(guide, edit: edit, format: .markdown, to: folder) { _ in }
        let text = try String(contentsOf: folder.appendingPathComponent("README.md"), encoding: .utf8)
        XCTAssertTrue(text.hasPrefix("# New \\[Draft\\] Guide\n"))
        XCTAssertFalse(text.contains("Hidden action"))
        XCTAssertTrue(text.contains("00:00:00.200\n\nFirst action"))
        XCTAssertTrue(text.contains("00:00:00.000\n\nLast action"))
        XCTAssertTrue(text.contains("!\\[image\\](remote) \\<img\\>"))
        XCTAssertFalse(text.contains(root.path))
        let images = folder.appendingPathComponent("images")
        XCTAssertEqual(try files.contentsOfDirectory(atPath: images.path).sorted(), ["step-001.png", "step-002.png"])
        for (i, name) in ["images/step-001.png", "images/step-002.png"].enumerated() {
            XCTAssertTrue(text.contains("](\(name))"))
            let picture = try XCTUnwrap(CIImage(contentsOf: folder.appendingPathComponent(name)))
            var pixel = [UInt8](repeating: 0, count: 4)
            RenderScene.context.render(
                picture, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 160, y: 90, width: 1, height: 1),
                format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
            if i == 0 {
                XCTAssertEqual(Array(pixel.prefix(3)), [0, 0, 0])
            } else {
                XCTAssertGreaterThan(pixel[0], 200)
            }
        }

        let pdf = root.appendingPathComponent("guide.pdf")
        try await GuideExport.write(guide, edit: edit, format: .pdf, to: pdf) { _ in }
        let document = try XCTUnwrap(PDFDocument(url: pdf))
        XCTAssertEqual(document.pageCount, 2)
        XCTAssertFalse(try XCTUnwrap(document.string).contains("Hidden action"))
        let first = try XCTUnwrap(document.page(at: 0))
        XCTAssertTrue(try XCTUnwrap(first.string).contains("First action"))
        XCTAssertTrue(try XCTUnwrap(first.string).contains("00:00:00.200"))
        XCTAssertTrue(try XCTUnwrap(document.page(at: 1)?.string).contains("Last action"))
        let page = try XCTUnwrap(first.pageRef)
        let box = page.getBoxRect(.mediaBox)
        let bitmap = try XCTUnwrap(
            CGContext(
                data: nil, width: Int(box.width), height: Int(box.height), bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        bitmap.setFillColor(CGColor(gray: 1, alpha: 1))
        bitmap.fill(box)
        bitmap.drawPDFPage(page)
        let center = try XCTUnwrap(bitmap.data).advanced(
            by: Int(box.midY) * bitmap.bytesPerRow + Int(box.midX) * 4)
        XCTAssertLessThan(center.load(as: UInt8.self), 10)
        XCTAssertLessThan(center.load(fromByteOffset: 2, as: UInt8.self), 10)
    }

    func testGuidePaginatesAndCancellationLeavesNoPartialOutput() async throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: root) }
        let source = root.appendingPathComponent("guide.mov")
        try await writeSource(to: source, using: RenderScene.context)
        let edit = Edit(source: source, duration: 1.2)
        let long = String(repeating: "\u{70B9}\u{51FB}\u{5BFC}\u{51FA}\n", count: 70) + "Final line"
        let guide = StepGuide(title: "Export", steps: [.init(time: 0, text: long)])
        let url = root.appendingPathComponent("guide.pdf")
        try await GuideExport.write(guide, edit: edit, format: .pdf, to: url) { _ in }
        let pdf = try XCTUnwrap(PDFDocument(url: url))
        XCTAssertGreaterThan(pdf.pageCount, 1)
        XCTAssertTrue(try XCTUnwrap(pdf.page(at: pdf.pageCount - 1)?.string).contains("Final line"))

        let expected = try files.contentsOfDirectory(atPath: root.path).sorted()
        let cancel = root.appendingPathComponent("cancel")
        for format in [GuideExport.Format.markdown, .pdf, .interactive] {
            let task = Task {
                try await GuideExport.write(guide, edit: edit, format: format, to: cancel) { _ in
                    withUnsafeCurrentTask { $0?.cancel() }
                }
            }
            do {
                try await task.value
                XCTFail("Cancelled guide should not be published.")
            } catch is CancellationError {}
            XCTAssertEqual(try files.contentsOfDirectory(atPath: root.path).sorted(), expected)
        }
    }
}

final class GuideExportTests: XCTestCase {
    func testGuideRejectsPrivateProseAndTrimmedOnlyGuidesBeforeLoadingMedia() async throws {
        let target = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let edit = Edit(source: target, duration: 2, cuts: [.init(start: 1, end: 2)])
        for guide in [
            StepGuide(title: "Demo", steps: [.init(time: 1.5, text: "Removed")]),
            StepGuide(title: "demo@example.test", steps: [.init(time: 0, text: "Select")]),
            StepGuide(title: "Demo", steps: [.init(time: 0, text: "Choose private project")]),
        ] {
            do {
                try await GuideExport.write(guide, edit: edit, format: .pdf, to: target, terms: ["Private"]) { _ in }
                XCTFail("An empty or private guide should not be published.")
            } catch CreativeIssue.invalid {}
            XCTAssertFalse(FileManager.default.fileExists(atPath: target.path))
        }
    }

    func testExistingDestinationIsNeverReplaced() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let data = Data("Keep this file".utf8)
        try data.write(to: file)
        for format in [GuideExport.Format.markdown, .pdf, .interactive] {
            do {
                let guide = StepGuide(title: "Draft", steps: [.init(time: 0, text: "Start")])
                try await GuideExport.write(guide, edit: Edit(source: file, duration: 2), format: format, to: file) {
                    _ in
                }
                XCTFail("Expected an existing destination error.")
            } catch let error as CocoaError {
                XCTAssertEqual(error.code, .fileWriteFileExists)
            }
        }
        XCTAssertEqual(try Data(contentsOf: file), data)
    }
}
