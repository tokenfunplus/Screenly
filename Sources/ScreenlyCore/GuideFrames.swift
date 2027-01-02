import AVFoundation
import CoreImage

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

    public func png(for step: GuideStep, annotated: Bool = true) async throws -> Data {
        var picture = try await protectedFrame(at: step.time)
        if annotated, let click = step.point {
            picture = try Self.mark(picture, point: click)
        }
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

    private static func mark(_ image: CIImage, point: CGPoint) throws -> CIImage {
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
                })
        else { throw RenderError.noVideo }
        return marker.composited(over: image)
    }
}
