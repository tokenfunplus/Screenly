import CoreImage.CIFilterBuiltins
import CoreText
import Foundation

/// Immutable edit data and thread-safe artwork caches shared by AVFoundation's rendering workers.
final class RenderScene: @unchecked Sendable {
    private let style: VideoStyle
    private let clicks: [PointerSample]
    private let motion: [PointerSample]
    private let captions: [Caption]
    private let art = NSCache<NSString, CIImage>()
    private let cacheLock = NSLock()

    init(_ edit: Edit) {
        style = edit.style
        // Project only visible clicks onto the finished movie. A click in a removed pause
        // must never zoom the following shot or emit a ring at the splice.
        var events: [PointerSample] = []
        var titles: [Caption] = []
        var offset = 0.0
        var moves: [PointerSample] = []
        var index = 0
        for span in edit.kept {
            // The capture session emits motion in chronological order. Keep only points
            // in retained ranges and put a break at every cut to avoid interpolating over it.
            while index < edit.motion.count, edit.motion[index].time < span.end {
                let point = edit.motion[index]
                index += 1
                if point.time >= span.start {
                    moves.append(PointerSample(time: offset + point.time - span.start, x: point.x, y: point.y))
                }
            }
            if !moves.isEmpty {
                moves.append(PointerSample(time: offset + span.duration, x: -1, y: -1))
            }
            for point in edit.clicks where point.time >= span.start && point.time < span.end {
                events.append(PointerSample(time: offset + point.time - span.start, x: point.x, y: point.y))
            }
            for line in edit.captions where line.end > span.start && line.start < span.end {
                titles.append(
                    Caption(
                        start: offset + max(line.start, span.start) - span.start,
                        end: offset + min(line.end, span.end) - span.start, text: line.text))
            }
            offset += span.duration
        }
        motion = moves
        clicks = events.sorted { $0.time < $1.time }
        captions = titles.sorted { $0.start < $1.start }
        art.countLimit = 16
    }

    /// Position at the frame timestamp, interpolated only during continuous movement.
    func pointer(at time: Double) -> (x: Double, y: Double, opacity: Double)? {
        guard style.showHalo else { return nil }
        var low = 0
        var high = motion.count
        while low < high {
            let mid = low + (high - low) / 2
            if motion[mid].time <= time { low = mid + 1 } else { high = mid }
        }
        guard low > 0 else { return nil }
        let current = motion[low - 1]
        let age = time - current.time
        guard current.x >= 0, age < 0.65 else { return nil }
        if low < motion.count {
            let next = motion[low]
            let gap = next.time - current.time
            if next.x >= 0, gap > 0, gap < 0.13 {
                let amount = age / gap
                return (
                    current.x + (next.x - current.x) * amount,
                    current.y + (next.y - current.y) * amount, 1
                )
            }
        }
        return (current.x, current.y, min(1, (0.65 - age) / 0.35))
    }

    /// Ease in before each click and blend destinations when clicks arrive in rapid succession.
    func camera(at time: Double) -> (zoom: Double, focus: CGPoint) {
        var total = 0.0
        var intensity = 0.0
        var focus = CGPoint.zero
        func ease(_ value: Double) -> Double {
            let t = max(0, min(1, value))
            return t * t * (3 - 2 * t)
        }
        if style.zoom > 1 {
            for click in clicks {
                let age = time - click.time
                if age < -0.52 { break }
                if age >= 2.2 { continue }
                let envelope = ease((age + 0.52) / 0.55) * ease((2.2 - age) / 0.86)
                // Favor the latest click without abruptly jumping from the preceding target.
                let weight = envelope * exp(-2.5 * age)
                total += weight
                intensity = max(intensity, envelope)
                focus.x += click.x * weight
                focus.y += (1 - click.y) * weight
            }
        }
        guard total > 0 else { return (1, .zero) }
        func anchor(_ value: CGFloat) -> CGFloat { min(1, max(0, value / total * 1.5 - 0.25)) }
        return (1 + intensity * (style.zoom - 1), CGPoint(x: anchor(focus.x), y: anchor(focus.y)))
    }

    func frame(_ image: CIImage, size: CGSize, time: Double) -> CIImage {
        let canvas = CGRect(origin: .zero, size: size)
        let edge = min(size.width, size.height)
        let inset = style.backdrop == .none ? 0 : max(0, min(style.inset, 0.18))
        let window = canvas.insetBy(dx: size.width * inset, dy: size.height * inset)
        let (zoom, focus) = camera(at: time)
        let x = window.minX - window.width * (zoom - 1) * focus.x
        let y = window.minY - window.height * (zoom - 1) * focus.y
        let scaleX = window.width * zoom / image.extent.width
        let scaleY = window.height * zoom / image.extent.height
        let transform = CGAffineTransform(
            a: scaleX, b: 0, c: 0, d: scaleY,
            tx: x - image.extent.minX * scaleX, ty: y - image.extent.minY * scaleY)
        var result = image.clampedToExtent().transformed(by: transform).cropped(to: window)
        if let pointer = pointer(at: time) {
            let center = CGPoint(
                x: x + window.width * zoom * pointer.x,
                y: y + window.height * zoom * (1 - pointer.y))
            let tint = CIColor(red: 1, green: 0.85, blue: 0.36, alpha: pointer.opacity * 0.32)
            let gradient = CIFilter.radialGradient()
            gradient.center = center
            gradient.radius0 = Float(edge * 0.022)
            gradient.radius1 = Float(edge * 0.032)
            gradient.color0 = tint
            gradient.color1 = .clear
            if let glow = gradient.outputImage { result = glow.composited(over: result).cropped(to: window) }
        }
        if style.showClicks, let stamp = Self.ring {
            for click in clicks {
                let age = time - click.time
                if age < 0 { break }
                if age >= 0.55 { continue }
                let fade = 1 - age / 0.55
                let scale = edge * (0.025 + 0.058 * (1 - fade * fade)) / stamp.extent.width
                let point = CGPoint(x: x + window.width * zoom * click.x, y: y + window.height * zoom * (1 - click.y))
                let pulse = stamp.transformed(
                    by: CGAffineTransform(translationX: point.x, y: point.y)
                        .scaledBy(x: scale, y: scale)
                )
                .applyingFilter("CIColorMatrix", parameters: ["inputAVector": CIVector(x: 0, y: 0, z: 0, w: fade)])
                result = pulse.composited(over: result).cropped(to: window)
            }
        }
        let key = "\(size.width)x\(size.height)"
        if inset > 0 {
            let radius = min(edge * 0.018, edge * inset)
            let backdrop = cached("bg-\(key)") { background(canvas: canvas, window: window, radius: radius) }
            let mask = CIFilter.roundedRectangleGenerator()
            mask.extent = window
            mask.radius = Float(radius)
            mask.color = .white
            if let shape = mask.outputImage, let backdrop {
                let blend = CIFilter.blendWithAlphaMask()
                blend.maskImage = shape
                blend.backgroundImage = backdrop
                blend.inputImage = result
                result = blend.outputImage ?? result
            }
        }
        if style.showCaptions, let line = captions.first(where: { $0.start <= time && time < $0.end }),
            let overlay = cached(
                "caption-\(key)-\(line.start)-\(line.text)",
                make: {
                    Self.caption(line.text, in: window)
                })
        {
            result = overlay.composited(over: result)
        }
        return result.cropped(to: canvas)
    }

    private func cached(_ key: String, make: () -> CIImage?) -> CIImage? {
        // A worker pool can ask for the first frame concurrently. Share the large backdrop bitmap.
        cacheLock.lock()
        defer { cacheLock.unlock() }
        if let image = art.object(forKey: key as NSString) { return image }
        guard let image = make() else { return nil }
        art.setObject(image, forKey: key as NSString)
        return image
    }

    private static func bitmap(_ size: CGSize, draw: (CGContext) -> Void) -> CIImage? {
        guard
            let context = CGContext(
                data: nil, width: Int(ceil(size.width)), height: Int(ceil(size.height)),
                bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        draw(context)
        guard let image = context.makeImage() else { return nil }
        return CIImage(cgImage: image)
    }

    private func background(canvas: CGRect, window: CGRect, radius: CGFloat) -> CIImage? {
        Self.bitmap(canvas.size) { context in
            let colors = style.backdrop.colors.map { rgb in
                CGColor(
                    srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                    blue: CGFloat(rgb & 255) / 255, alpha: 1)
            }
            if let gradient = CGGradient(
                colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                colors: colors as CFArray, locations: nil)
            {
                context.drawLinearGradient(
                    gradient, start: CGPoint(x: 0, y: canvas.height),
                    end: CGPoint(x: canvas.width, y: 0), options: [])
            }
            context.setShadow(
                offset: CGSize(width: 0, height: -radius * 0.8), blur: radius * 2,
                color: CGColor(gray: 0, alpha: 0.58))
            context.setFillColor(CGColor(gray: 0, alpha: 1))
            context.addPath(CGPath(roundedRect: window, cornerWidth: radius, cornerHeight: radius, transform: nil))
            context.fillPath()
        }
    }

    private static let ring = bitmap(CGSize(width: 160, height: 160)) { context in
        let circle = CGRect(x: 10, y: 10, width: 140, height: 140)
        context.setFillColor(CGColor(srgbRed: 0.34, green: 0.78, blue: 1, alpha: 0.22))
        context.fillEllipse(in: circle)
        context.setStrokeColor(CGColor(gray: 0, alpha: 0.34))
        context.setLineWidth(14)
        context.strokeEllipse(in: circle)
        context.setStrokeColor(CGColor(gray: 1, alpha: 1))
        context.setLineWidth(8)
        context.strokeEllipse(in: circle)
    }?.transformed(by: CGAffineTransform(translationX: -80, y: -80))

    /// Draw only the subtitle plate. Rasterizing this small overlay once per cue keeps
    /// typography identical in the preview, exported movie and animated GIF.
    private static func caption(_ text: String, in window: CGRect) -> CIImage? {
        let size = window.size
        let short = min(size.width, size.height)
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        var em = short * 0.048
        var lines: [CTLine] = []
        var width = CGFloat.zero
        repeat {
            lines.removeAll()
            width = 0
            let font = CTFontCreateWithName("HelveticaNeue-Medium" as CFString, em, nil)
            let string = NSAttributedString(
                string: value,
                attributes: [
                    .init(kCTFontAttributeName as String): font,
                    .init(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1),
                ])
            let setter = CTTypesetterCreateWithAttributedString(string)
            var index = 0
            while index < string.length {
                let count = max(1, CTTypesetterSuggestLineBreak(setter, index, size.width * 0.82))
                let line = CTTypesetterCreateLine(setter, CFRange(location: index, length: count))
                width = max(width, CTLineGetTypographicBounds(line, nil, nil, nil))
                lines.append(line)
                index += count
            }
            if lines.count <= 3 || em <= short * 0.024 { break }
            em *= 0.9
        } while true
        let spacing = em * 1.22
        let plate = CGSize(
            width: ceil(width + em * 1.3),
            height: ceil(spacing * CGFloat(lines.count) + em * 0.55))
        guard plate.height <= size.height else { return nil }
        return bitmap(plate) { context in
            context.setFillColor(CGColor(gray: 0.035, alpha: 0.84))
            context.addPath(
                CGPath(
                    roundedRect: CGRect(origin: .zero, size: plate),
                    cornerWidth: em * 0.32, cornerHeight: em * 0.32, transform: nil))
            context.fillPath()
            for (index, line) in lines.reversed().enumerated() {
                let left = (plate.width - CTLineGetTypographicBounds(line, nil, nil, nil)) / 2
                context.textPosition = CGPoint(x: left, y: em * 0.55 + CGFloat(index) * spacing)
                CTLineDraw(line, context)
            }
        }?.transformed(
            by: CGAffineTransform(
                translationX: round(window.midX - plate.width / 2),
                y: round(window.minY + short * 0.04)))
    }
}
