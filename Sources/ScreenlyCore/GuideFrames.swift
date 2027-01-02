import AVFoundation
import CoreImage
import CoreText
import ImageIO

/// Full source pictures for a single edit snapshot. Export, preview and label lookup all
/// go through the same privacy pass, even when the video has never been scanned.
public actor GuideFrames {
    private let generator: AVAssetImageGenerator
    private let edit: Edit
    private let edge: Int
    private let terms: [String]

    public init(edit: Edit, edge: Int = 1600, terms: [String] = []) {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: edit.source))
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        // Run the privacy scan at full guide resolution even for small previews.
        let side = max(1600, edge)
        generator.maximumSize = CGSize(width: side, height: side)
        self.generator = generator
        self.edit = edit
        self.edge = edge
        self.terms = terms
    }

    public func png(
        for step: GuideStep, annotated: Bool = true, stepNumber: Int = 1, branded: Bool = false
    ) async throws -> Data {
        guard step.isValid(duration: edit.duration) else { throw RenderError.noVideo }
        var picture = try await protectedFrame(at: step.time)
        let viewport = step.viewport
        if viewport.width < 1 {
            let frame = picture.extent
            let rect = CGRect(
                x: frame.minX + frame.width * viewport.minX, y: frame.maxY - frame.height * viewport.maxY,
                width: frame.width * viewport.width, height: frame.height * viewport.height
            ).integral.intersection(frame)
            picture = picture.cropped(to: rect).transformed(by: .init(translationX: -rect.minX, y: -rect.minY))
        }
        if annotated, let click = step.point {
            let safe = StepGuide.isSensitive(step.text, terms: terms) ? "" : step.text
            let caption = safe.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            let label: String?
            switch step.marker ?? .arrow {
            case .arrow: label = nil
            case .number: label = String(stepNumber)
            case .callout: label = caption.isEmpty ? String(stepNumber) : String(caption.prefix(42))
            }
            picture = try Self.mark(picture, point: step.displayPoint(click), label: label)
        }
        if branded { picture = try Self.brand(picture, style: edit.style, terms: terms) }
        let longest = max(picture.extent.width, picture.extent.height)
        if longest > CGFloat(edge) {
            picture = picture.applyingFilter(
                "CILanczosScaleTransform", parameters: [kCIInputScaleKey: CGFloat(edge) / longest])
        }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let png = RenderScene.context.pngRepresentation(of: picture, format: .RGBA8, colorSpace: space)
        else { throw CocoaError(.fileWriteUnknown) }
        try Task.checkCancellation()
        return png
    }

    public func label(for step: GuideStep) async throws -> String? {
        guard let point = step.point else { return nil }
        let image = try await protectedFrame(at: step.time)
        let click = try Self.position(point, in: image.extent)
        let crop = CGRect(origin: click, size: .zero)
            .insetBy(dx: -170, dy: -55).integral.intersection(image.extent)
        guard let patch = RenderScene.context.createCGImage(image, from: crop) else { throw RenderError.noVideo }
        let observations = try FrameReview.recognize(patch, faces: false)
        try Task.checkCancellation()
        // Only a short control label directly under the pointer can enter the written instructions.
        for (rect, text) in observations {
            let bounds = CGRect(
                x: rect.minX * crop.width + crop.minX, y: rect.minY * crop.height + crop.minY,
                width: rect.width * crop.width, height: rect.height * crop.height)
            guard bounds.insetBy(dx: -6, dy: -5).contains(click),
                let label = text?.trimmingCharacters(in: .whitespacesAndNewlines),
                (1...36).contains(label.count), label.contains(where: { $0.isLetter }),
                !label.contains(where: { "@/:\\=".contains($0) }),
                !FrameReview.sensitive(label, terms: terms)
            else { continue }
            return label
        }
        return nil
    }

    private func protectedFrame(at time: Double) async throws -> CIImage {
        try Task.checkCancellation()
        guard edge > 0, edit.source.isFileURL, let range = edit.kept.first(where: { $0.start <= time && time < $0.end })
        else { throw RenderError.noVideo }
        var frame = try await generator.image(at: Renderer.mediaTime(time))
        // Immediately after a fractional cut the frame containing the requested time
        // can start in a deleted span. Try the next sample inside this span only.
        if frame.actualTime.seconds < range.start {
            let next = min(time + 1.0 / Double(max(1, edit.capture?.fps ?? 24)), range.end - 1.0 / 60_000)
            guard next > time else { throw RenderError.noVideo }
            try Task.checkCancellation()
            frame = try await generator.image(at: Renderer.mediaTime(next))
        }
        let actual = frame.actualTime.seconds
        guard range.start <= actual, actual < range.end else { throw RenderError.noVideo }
        try Task.checkCancellation()
        let boxes = try FrameReview.recognize(frame.image, faces: false)
        try Task.checkCancellation()
        return Self.protect(
            CIImage(cgImage: frame.image), edit: edit, requested: time, sampled: actual, boxes: boxes, terms: terms)
    }

    /// A sample can straddle a mask boundary. Cover the union at both source timestamps.
    /// Do not bring camera, wallpaper, captions or other external artwork into the screenshot.
    static func protect(
        _ image: CIImage, edit: Edit, requested: Double, sampled: Double, boxes: [(CGRect, String?)], terms: [String]
    ) -> CIImage {
        let lower = min(requested, sampled)
        let upper = max(requested, sampled)
        var picture = Edit(source: edit.source, duration: edit.duration)
        var masks = (edit.masks ?? []).compactMap { mask -> PrivacyMask? in
            guard mask.start <= upper, mask.end > lower else { return nil }
            let area = mask.area(at: lower).union(mask.area(at: upper))
            return PrivacyMask(
                start: 0, end: edit.duration, x: area.minX, y: area.minY, width: area.width, height: area.height,
                effect: mask.effect)
        }
        for (rect, text) in boxes {
            guard let text, FrameReview.sensitive(text, terms: terms) else { continue }
            masks.append(FrameReview.mask(rect: rect, seconds: requested, interval: 0.125, duration: edit.duration))
        }
        picture.masks = masks
        let drawings = (edit.capture?.drawings ?? []).compactMap { drawing -> CaptureDrawing? in
            guard drawing.start <= upper, drawing.end > lower else { return nil }
            return CaptureDrawing(kind: drawing.kind, points: drawing.points, start: 0, end: edit.duration)
        }
        picture.capture = CaptureMetadata(drawings: drawings)
        return RenderScene(picture).annotate(image, sourceTime: requested)
    }

    private static func position(_ point: CGPoint, in rect: CGRect) throws -> CGPoint {
        guard (0...1).contains(point.x), (0...1).contains(point.y) else { throw CreativeIssue.invalid }
        return CGPoint(x: rect.minX + rect.width * point.x, y: rect.maxY - rect.height * point.y)
    }

    /// Add a short, high-contrast label without rendering outside the cropped image.
    private static func tag(
        _ text: String, size: CGSize, anchor: CGPoint, em: CGFloat, in cg: CGContext
    ) {
        let font = CTFontCreateWithName("HelveticaNeue-Bold" as CFString, em, nil)
        let copy = NSAttributedString(
            string: text,
            attributes: [
                .init(kCTFontAttributeName as String): font,
                .init(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1),
            ])
        let line = CTLineCreateWithAttributedString(copy)
        let width = min(size.width * 0.77, CTLineGetTypographicBounds(line, nil, nil, nil))
        let bubble = CGSize(width: width + em, height: em * 1.7)
        let rect = CGRect(
            x: min(size.width - bubble.width, max(0, anchor.x - bubble.width / 2)),
            y: min(size.height - bubble.height, max(0, anchor.y - bubble.height / 2)),
            width: bubble.width, height: bubble.height)
        cg.saveGState()
        defer { cg.restoreGState() }
        cg.setFillColor(CGColor(srgbRed: 0.21, green: 0.16, blue: 0.55, alpha: 0.97))
        cg.addPath(CGPath(roundedRect: rect, cornerWidth: em * 0.5, cornerHeight: em * 0.5, transform: nil))
        cg.fillPath()
        cg.textMatrix = .identity
        cg.textPosition = CGPoint(x: rect.minX + em * 0.5, y: rect.midY - em * 0.35)
        let dots = CTLineCreateWithAttributedString(
            NSAttributedString(string: "…", attributes: copy.attributes(at: 0, effectiveRange: nil)))
        CTLineDraw(CTLineCreateTruncatedLine(line, width, .end, dots) ?? line, cg)
    }

    private static func brand(_ image: CIImage, style: VideoStyle, terms: [String]) throws -> CIImage {
        let size = image.extent.size
        let em = min(size.width, size.height) * 0.03
        var logo: CGImage?
        if let url = style.watermark {
            guard url.isFileURL, let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                let thumbnail = CGImageSourceCreateThumbnailAtIndex(
                    source, 0,
                    [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceThumbnailMaxPixelSize: 512,
                    ] as CFDictionary)
            else { throw CocoaError(.fileReadCorruptFile) }
            logo = thumbnail
        }
        let text = style.brand?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !StepGuide.isSensitive(text, terms: terms) else { throw CreativeIssue.invalid }
        guard
            let stamp = RenderScene.bitmap(
                size,
                draw: { cg in
                    if !text.isEmpty {
                        tag(text, size: size, anchor: CGPoint(x: 0, y: size.height - em * 1.4), em: em, in: cg)
                    }
                    if let logo {
                        let scale = em * 3 / CGFloat(max(logo.width, logo.height))
                        let width = CGFloat(logo.width) * scale
                        let height = CGFloat(logo.height) * scale
                        cg.draw(
                            logo,
                            in: CGRect(
                                x: size.width - width - em, y: size.height - height - em, width: width, height: height))
                    }
                })
        else { throw RenderError.noVideo }
        return stamp.composited(over: image)
    }

    private static func mark(_ image: CIImage, point: CGPoint, label: String?) throws -> CIImage {
        let center = try position(point, in: image.extent)
        let radius = max(7, min(image.extent.width, image.extent.height) * 0.023)
        let ring = CGRect(origin: center, size: .zero).insetBy(dx: -radius, dy: -radius)
        guard
            let marker = RenderScene.bitmap(
                image.extent.size,
                draw: { cg in
                    // Put the tail toward the picture interior so edge clicks still have a visible arrow.
                    let dx: CGFloat = center.x < image.extent.midX ? 1 : -1
                    let dy: CGFloat = center.y < image.extent.midY ? 1 : -1
                    func offset(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                        CGPoint(x: center.x + dx * radius * x, y: center.y + dy * radius * y)
                    }
                    cg.setLineCap(.round)
                    cg.setLineJoin(.round)
                    func draw(width: CGFloat, color: CGColor) {
                        cg.setLineWidth(radius * width)
                        cg.setStrokeColor(color)
                        cg.strokeEllipse(in: ring)
                        cg.move(to: offset(3, 3))
                        cg.addLine(to: offset(1.05, 1.05))
                        cg.move(to: offset(2.1, 1.2))
                        cg.addLine(to: offset(1.05, 1.05))
                        cg.addLine(to: offset(1.2, 2.1))
                        cg.strokePath()
                    }
                    draw(width: 0.32, color: CGColor(gray: 1, alpha: 1))
                    draw(width: 0.17, color: CGColor(srgbRed: 0.93, green: 0.12, blue: 0.28, alpha: 1))
                    if let label {
                        tag(label, size: image.extent.size, anchor: offset(3.6, 3.6), em: radius * 1.4, in: cg)
                    }
                })
        else { throw RenderError.noVideo }
        return marker.composited(over: image)
    }
}
