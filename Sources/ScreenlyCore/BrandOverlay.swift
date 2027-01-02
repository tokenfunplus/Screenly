import CoreImage
import CoreText
import Foundation

/// Fade brand titles over the opening and closing shots on the edited clock.
enum BrandOverlay {
    static func apply(to image: CIImage, edit: Edit, sourceTime: Double) -> CIImage {
        guard edit.style.openingTitle != nil || edit.style.closingTitle != nil else { return image }
        let time = edit.outputTime(at: sourceTime)
        let limit = min(2.6, edit.outputDuration / 2)
        let edge = min(time, edit.outputDuration - time)
        guard edge < limit, limit > 0,
            let text = (time < limit ? edit.style.openingTitle : edit.style.closingTitle)?.trimmingCharacters(
                in: .whitespacesAndNewlines), !text.isEmpty
        else { return image }
        let opacity = max(0, min(1, (limit - edge) * 4))
        let w = image.extent.width
        let h = image.extent.height
        let size = min(w / 21, h / 11)
        guard
            let title = RenderScene.bitmap(
                CGSize(width: w, height: size * 2.2),
                draw: { ctx in
                    ctx.setFillColor(CGColor(gray: 0.04, alpha: 0.82 * opacity))
                    ctx.fill(CGRect(x: 0, y: 0, width: w, height: size * 2.2))
                    let attributes: [NSAttributedString.Key: Any] = [
                        .init(kCTFontAttributeName as String): CTFontCreateWithName(
                            (edit.style.captionFace ?? .bold).rawValue as CFString, size, nil),
                        .init(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: opacity),
                    ]
                    let line = CTLineCreateWithAttributedString(
                        NSAttributedString(string: String(text.prefix(100)), attributes: attributes))
                    let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
                    let scale = min(1, w * 0.9 / max(1, bounds.width))
                    ctx.translateBy(x: w / 2, y: size * 1.1)
                    ctx.scaleBy(x: scale, y: scale)
                    ctx.textPosition = CGPoint(x: -bounds.midX, y: -bounds.midY)
                    CTLineDraw(line, ctx)
                })
        else { return image }
        return title.transformed(by: .init(translationX: 0, y: (h - title.extent.height) / 2)).composited(over: image)
    }
}
