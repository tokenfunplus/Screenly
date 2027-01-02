import CoreText
import Foundation
import ImageIO

public enum GuideExport {
    public enum Format: Sendable {
        case markdown, pdf, interactive

        public var fileSuffix: String {
            switch self {
            case .markdown: ""
            case .pdf: ".pdf"
            case .interactive: ".svg"
            }
        }
    }

    /// Publish one new folder, PDF or standalone SVG. Re-render every step so edits to masks apply even to saved guides.
    public static func write(
        _ guide: StepGuide, edit: Edit, format: Format, to url: URL, terms: [String] = [],
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        try Task.checkCancellation()
        let files = FileManager.default
        guard !files.fileExists(atPath: url.path) else { throw CocoaError(.fileWriteFileExists) }
        let guide = guide.visible(in: edit)
        guard guide.ready, guide.isValid(duration: edit.duration) else { throw CreativeIssue.invalid }
        let title = guide.title.split(whereSeparator: \.isNewline).joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)

        // Image masks cannot protect searchable text or the PDF title metadata.
        guard !StepGuide.isSensitive(title, terms: terms),
            !guide.steps.contains(where: { StepGuide.isSensitive($0.text, terms: terms) })
        else { throw CreativeIssue.invalid }

        let stage = url.deletingLastPathComponent().appendingPathComponent(".screenly-\(UUID().uuidString)")
        try files.createDirectory(at: stage, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? files.removeItem(at: stage) }
        let document = stage.appendingPathComponent("guide.pdf")
        var pdf: CGContext?
        var markdown = "# \(literal(title))\n"
        let interactive = stage.appendingPathComponent("demo.svg")
        switch format {
        case .interactive:
            try await GuideDemo.render(guide, edit: edit, terms: terms, file: interactive, progress: progress)
            try Task.checkCancellation()
            try files.moveItem(at: interactive, to: url)
            progress(1)
            return
        case .markdown:
            try files.createDirectory(at: stage.appendingPathComponent("images"), withIntermediateDirectories: false)
        case .pdf:
            let metadata = [kCGPDFContextTitle as String: title, kCGPDFContextCreator as String: "Screenly"]
            pdf = CGContext(document as CFURL, mediaBox: nil, metadata as CFDictionary)
            guard pdf != nil else { throw CocoaError(.fileWriteUnknown) }
        }
        defer { pdf?.closePDF() }

        let language = guide.language.flatMap(InterfaceLanguage.init(rawValue:)) ?? .current
        let heading = language.string("Step %d")
        let frames = GuideFrames(edit: edit, terms: terms)
        let count = guide.steps.count
        var pages = 0
        for (i, step) in guide.steps.enumerated() {
            try Task.checkCancellation()
            let png = try await frames.png(for: step, stepNumber: i + 1, branded: guide.useBrand == true)
            let label = String(format: heading, i + 1)
            let time = try timestamp(edit.outputTime(at: step.time))
            try autoreleasepool {
                if let pdf {
                    let page = GuidePage(title: title, marker: "\(label)  /  \(count)", time: time, text: step.text)
                    pages += try page.draw(png: png, in: pdf, firstPage: pages + 1)
                } else {
                    let name = String(format: "images/step-%03d.png", i + 1)
                    try png.write(to: stage.appendingPathComponent(name), options: .withoutOverwriting)
                    markdown += "\n## \(label) · \(time)\n\n\(literal(step.text))\n\n![\(label)](\(name))\n"
                }
            }
            progress(Double(i + 1) / Double(count + 1))
        }
        if format == .pdf {
            pdf?.closePDF()
            pdf = nil
            guard CGPDFDocument(document as CFURL)?.numberOfPages == pages else { throw CocoaError(.fileWriteUnknown) }
        } else {
            try markdown.write(to: stage.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)
        }
        try Task.checkCancellation()
        try files.moveItem(at: format == .pdf ? document : stage, to: url)
        progress(1)
    }

    private static func timestamp(_ seconds: Double) throws -> String {
        guard let ms = Int(exactly: (seconds * 1000).rounded()), ms >= 0 else { throw CreativeIssue.invalid }
        return String(format: "%02d:%02d:%02d.%03d", ms / 3_600_000, ms / 60000 % 60, ms / 1000 % 60, ms % 1000)
    }

    /// Captured text and model output are prose, never embedded HTML or remote Markdown images.
    private static func literal(_ text: String) -> String {
        text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map { line in
            var result = ""
            for character in line.trimmingCharacters(in: .whitespaces) {
                if "\\`*_{}[]<>#|~&$".contains(character) || (result.isEmpty && "-=+".contains(character)) {
                    result.append("\\")
                }
                result.append(character)
            }
            return result
        }.joined(separator: "  \n")
    }
}

/// A landscape sheet for wide recordings and a portrait sheet for tall windows.
/// Core Text preserves selectable Unicode text and flows extra instructions onto continuation pages.
private struct GuidePage {
    let title: String
    let marker: String
    let time: String
    let text: String

    private let ink = CGColor(red: 0.10, green: 0.12, blue: 0.20, alpha: 1)
    private let accent = CGColor(red: 0.31, green: 0.26, blue: 0.78, alpha: 1)
    private let grey = CGColor(red: 0.33, green: 0.37, blue: 0.47, alpha: 1)
    private let rule = CGColor(red: 0.86, green: 0.88, blue: 0.93, alpha: 1)

    func draw(png: Data, in pdf: CGContext, firstPage: Int) throws -> Int {
        guard let source = CGImageSourceCreateWithData(png as CFData, nil),
            let picture = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { throw CocoaError(.fileReadCorruptFile) }

        let wide = picture.width * 3 > picture.height * 4
        let page = CGRect(x: 0, y: 0, width: wide ? 842 : 595, height: wide ? 595 : 842)
        let inset = page.insetBy(dx: 36, dy: 32)
        let copy = NSMutableAttributedString(attributedString: styled(title + "\n", 22, ink, bold: true))
        copy.append(styled(text, 15, ink))
        let framesetter = CTFramesetterCreateWithAttributedString(copy)
        var offset = 0
        var count = 0

        repeat {
            try Task.checkCancellation()
            count += 1
            var box = page
            pdf.beginPage(mediaBox: &box)
            defer { pdf.endPage() }
            pdf.textMatrix = .identity
            let header = inset.maxY - 10
            drawLabel(styled(marker, 12, accent, bold: true), at: inset.minX, y: header, in: pdf)
            drawLabel(styled(time, 12, grey), at: inset.maxX, y: header, in: pdf, right: true)
            pdf.setFillColor(rule)
            pdf.fill(CGRect(x: inset.minX, y: header - 13, width: inset.width, height: 1))
            pdf.setFillColor(accent)
            pdf.fill(CGRect(x: inset.minX, y: header - 13, width: 38, height: 2))
            drawLabel(styled("Screenly", 11, grey, bold: true), at: inset.minX, y: inset.minY - 6, in: pdf)
            drawLabel(
                styled("\(firstPage + count - 1)", 11, grey), at: inset.maxX, y: inset.minY - 6, in: pdf, right: true)

            let bottom = inset.minY + 18
            let limit = count == 1 ? inset.midY + 34 : bottom
            let space = CGRect(x: inset.minX, y: limit, width: inset.width, height: header - 26 - limit)
            let path = CGPath(rect: space, transform: nil)
            let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: offset, length: 0), path, nil)
            let length = CTFrameGetVisibleStringRange(frame).length
            let lines = CFArrayGetCount(CTFrameGetLines(frame))
            guard length > 0, lines > 0 else { throw CocoaError(.fileWriteUnknown) }
            CTFrameDraw(frame, pdf)
            offset += length

            if count == 1 {
                var last = CGPoint.zero
                CTFrameGetLineOrigins(frame, CFRange(location: lines - 1, length: 1), &last)
                let height = limit + last.y - 24 - bottom
                let scale = min(inset.width / CGFloat(picture.width), height / CGFloat(picture.height))
                let w = CGFloat(picture.width) * scale
                let h = CGFloat(picture.height) * scale
                let rect = CGRect(x: page.midX - w / 2, y: bottom + (height - h) / 2, width: w, height: h)
                pdf.draw(picture, in: rect)
                pdf.setStrokeColor(rule)
                pdf.stroke(rect.insetBy(dx: -0.5, dy: -0.5), width: 1)
            }
        } while offset < copy.length
        return count
    }

    private func styled(_ string: String, _ size: CGFloat, _ color: CGColor, bold: Bool = false) -> NSAttributedString {
        let font = CTFontCreateWithName((bold ? "HelveticaNeue-Bold" : "HelveticaNeue") as CFString, size, nil)
        return NSAttributedString(
            string: string,
            attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
            ])
    }

    private func drawLabel(
        _ text: NSAttributedString, at x: CGFloat, y: CGFloat, in pdf: CGContext, right: Bool = false
    ) {
        let line = CTLineCreateWithAttributedString(text)
        let width = CTLineGetTypographicBounds(line, nil, nil, nil)
        pdf.textPosition = CGPoint(x: x - (right ? width : 0), y: y)
        CTLineDraw(line, pdf)
    }
}
