import CoreImage.CIFilterBuiltins
import CoreMedia
import CoreText
import Foundation
import Vision

/// Immutable edit data and thread-safe artwork caches shared by AVFoundation's rendering workers.
final class RenderScene: @unchecked Sendable {
    private let edit: Edit
    private let cursor: CursorStyle?
    private let stamp: CIImage?
    private let gestures: [CursorInteraction]
    private let textFieldTimes: Set<Double>
    private let style: VideoStyle
    private let clicks: [PointerSample]
    private let motion: [PointerSample]
    private let captions: [Caption]
    private let art = NSCache<NSString, CIImage>()
    private let cacheLock = NSLock()

    private let ranges: [PlaybackRange]
    let videoTail: Renderer.VideoTail?
    private let focusEvents: [PointerSample]
    private let keyframes: [ZoomKeyframe]
    private let masks: [PrivacyMask]
    private let drawings: [CaptureDrawing]
    private let shortcuts: [Caption]
    private let wallpaper: CIImage?
    private let logo: CIImage?

    init(_ edit: Edit, videoTail: Renderer.VideoTail? = nil) {
        self.edit = edit
        let cursor = edit.capture?.independentCursor == true ? edit.style.cursor ?? CursorStyle() : nil
        self.cursor = cursor
        self.stamp = cursor.flatMap(CursorPath.stamp)
        style = edit.style
        self.videoTail = videoTail
        let projected = edit.playbackRanges
        // Compare frames to the same rounded splice times used by AVMutableComposition.
        ranges = projected.map {
            PlaybackRange(span: $0.span, outputStart: Renderer.mediaTime($0.outputStart).seconds, rate: $0.rate)
        }
        func project(_ time: Double) -> Double? {
            let index = projected.lowerIndex { $0.span.end > time }
            guard index < projected.count, projected[index].span.start <= time else { return nil }
            return projected[index].output(at: time)
        }
        func translate(_ point: PointerSample) -> PointerSample? {
            guard let time = project(point.time) else { return nil }
            return PointerSample(time: time, x: point.x, y: point.y)
        }
        clicks = edit.clicks.compactMap(translate).sorted { $0.time < $1.time }
        var moves: [PointerSample] = []
        var next = 0
        for (i, range) in projected.enumerated() {
            let span = range.span
            while next < edit.motion.count && edit.motion[next].time < span.end {
                let point = edit.motion[next]
                next += 1
                guard point.time >= span.start else { continue }
                moves.append(PointerSample(time: range.output(at: point.time), x: point.x, y: point.y))
            }
            if !moves.isEmpty && (i + 1 == projected.count || projected[i + 1].span.start > span.end) {
                moves.append(PointerSample(time: range.outputEnd, x: -1, y: -1))
            }
        }
        motion = CursorPath.smoothed(moves, clicks: clicks, strength: cursor?.smoothing ?? 0)
        var targets = clicks + (edit.capture?.focus ?? []).compactMap(translate)
        gestures = (edit.capture?.interactions ?? []).compactMap { event -> CursorInteraction? in
            guard let time = project(event.time) else { return nil }
            return CursorInteraction(time: time, kind: event.kind, x: event.x, y: event.y)
        }.sorted { $0.time < $1.time }
        textFieldTimes = Set(gestures.lazy.filter { $0.kind == .typingFocus }.map(\.time))
        // Follow the drag path while keeping the camera steady through scrolling.
        for event in gestures where event.kind == .drag {
            targets.append(.init(time: event.time, x: event.x, y: event.y))
        }
        if edit.style.preset == .tutorial {
            // Follow deliberate pointer stops, discarding jitter and brief travel between controls.
            var last: PointerSample?
            for i in moves.indices {
                let point = moves[i]
                guard point.x >= 0, point.time - (last?.time ?? -2) > 1.2 else { continue }
                if let last, hypot(last.x - point.x, last.y - point.y) < 0.12 { continue }
                let j = moves.lowerIndex { $0.time >= point.time + 0.3 }
                guard j == moves.count || (moves[j].x >= 0 && hypot(moves[j].x - point.x, moves[j].y - point.y) < 0.035)
                else { continue }
                targets.append(point)
                last = point
            }
        }
        let sorted = targets.sorted { $0.time < $1.time }
        if cursor != nil {
            var stable: [PointerSample] = []
            for event in sorted {
                if let previous = stable.last, event.time - previous.time < 0.52,
                    hypot(event.x - previous.x, event.y - previous.y) < 0.065
                {
                    continue
                }
                stable.append(event)
            }
            focusEvents = stable
        } else {
            focusEvents = sorted
        }
        keyframes = (edit.keyframes ?? []).compactMap { key in
            guard let time = project(key.time) else { return nil }
            return ZoomKeyframe(time: time, x: key.x, y: key.y, zoom: key.zoom)
        }.sorted { $0.time < $1.time }
        captions = edit.captions.sorted { $0.start < $1.start }
        // A solid mask must stay opaque even if an automatic text blur overlaps it.
        let regions = edit.masks ?? []
        masks = regions.filter { $0.effect == .gaussian } + regions.filter { $0.effect != .gaussian }
        drawings = edit.capture?.drawings ?? []
        shortcuts = edit.capture?.shortcuts ?? []
        func artwork(_ url: URL?) -> CIImage? {
            guard let url, url.isFileURL else { return nil }
            return CIImage(contentsOf: url, options: [.applyOrientationProperty: true])
        }
        wallpaper = artwork(edit.style.wallpaper)
        logo = artwork(edit.style.watermark)
        art.countLimit = 24
        art.totalCostLimit = 96 * 1024 * 1024
    }

    func sourceTime(at time: Double) -> Double {
        let i = max(0, ranges.lowerIndex { $0.outputStart > time } - 1)
        guard i < ranges.count else { return 0 }
        return ranges[i].span.start + (time - ranges[i].outputStart) * ranges[i].rate
    }

    /// Position at the frame timestamp, interpolated only during continuous movement.
    func pointer(at time: Double) -> (x: Double, y: Double, opacity: Double)? {
        guard style.showHalo || cursor != nil else { return nil }
        var low = 0
        var high = motion.count
        while low < high {
            let mid = low + (high - low) / 2
            if motion[mid].time <= time { low = mid + 1 } else { high = mid }
        }
        guard low > 0 else { return nil }
        let current = motion[low - 1]
        let age = time - current.time
        let visibility: Double = cursor == nil ? 0.65 : (cursor?.hideIdle == false ? .infinity : 1.35)
        guard (0...1).contains(current.x), (0...1).contains(current.y), age < visibility else { return nil }
        if low < motion.count {
            let next = motion[low]
            let gap = next.time - current.time
            if (0...1).contains(next.x), (0...1).contains(next.y), gap > 0, gap < 0.14 {
                let position = CursorPath.interpolate(
                    motion, index: low - 1, at: age / gap, strength: cursor?.smoothing ?? 0)
                return (Double(position.x), Double(position.y), 1.0)
            }
        }
        return (current.x, current.y, min(1, (visibility - age) / 0.35))
    }

    /// Ease in before each click and blend destinations when clicks arrive in rapid succession.
    func camera(at time: Double) -> (zoom: Double, focus: CGPoint) {
        func ease(_ value: Double) -> Double {
            let t = max(0, min(1, value))
            switch style.curve ?? .smooth {
            case .smooth: return t * t * (3 - 2 * t)
            case .linear: return t
            case .gentle: return t * t * t * (t * (t * 6 - 15) + 10)
            }
        }
        let rate = max(0.4, min(2.5, style.cameraSpeed ?? 1))
        let cinematic = style.preset == .cinematic
        let before = (cinematic ? 0.95 : 0.52) / rate
        let after = (cinematic ? 1.45 : 0.86) / rate
        let hold = (style.preset == .tutorial ? 2.2 : 1.34)
        // A focused text field is re-sampled every 2.5 s. Keep its framing stable between samples.
        let typingHold = 2.85
        let first =
            style.zoom > 1 ? focusEvents.lowerIndex { $0.time > time - typingHold - after } : focusEvents.endIndex
        var total = 0.0
        var intensity = 0.0
        var focus = CGPoint.zero
        for click in focusEvents[first...] {
            let age = time - click.time
            if age < -before { break }
            let duration = textFieldTimes.contains(click.time) ? typingHold : hold
            let envelope = ease((age + before) / (before + 0.03)) * ease((duration + after - age) / after)
            let weight = envelope * exp((cinematic ? -1.2 : -2.5) * age)
            total += weight
            intensity = max(intensity, envelope)
            focus.x += click.x * weight
            focus.y += (1 - click.y) * weight
        }
        func anchor(_ value: CGFloat) -> CGFloat { total > 0 ? min(1, max(0, value / total * 1.5 - 0.25)) : 0.5 }
        var point = CGPoint(x: anchor(focus.x), y: anchor(focus.y))
        let firstGesture = gestures.lowerIndex { $0.time > time - 1.08 }
        var easing = 0.0
        for event in gestures[firstGesture...] {
            let age = time - event.time
            if age < -0.42 { break }
            guard event.kind != .typingFocus else { continue }
            let reduction = event.kind == .scroll ? 0.92 : 0.60
            easing = max(easing, reduction * ease((age + 0.42) / 0.42) * ease((1.08 - age) / 0.68))
        }
        var zoom = 1 + intensity * (style.zoom - 1) * (1 - easing)
        // Nearby manual keyframes interpolate, isolated keyframes ease in and return to the automatic camera.
        let next = keyframes.lowerIndex { $0.time > time }
        let a = next > 0 ? keyframes[next - 1] : nil
        let b = next < keyframes.count ? keyframes[next] : nil
        func mix(_ from: Double, _ to: Double, _ t: Double) -> Double { from + (to - from) * t }
        if let a, let b, b.time - a.time < 4.0 {
            let f = ease((time - a.time) / (b.time - a.time))
            zoom = mix(a.zoom, b.zoom, f)
            point = CGPoint(x: mix(a.x, b.x, f), y: 1 - mix(a.y, b.y, f))
        } else if let key = [a, b].compactMap({ $0 }).min(by: { abs(time - $0.time) < abs(time - $1.time) }) {
            let f = ease((1.8 - abs(time - key.time)) / min(1.6, max(after, before)))
            zoom = mix(zoom, key.zoom, f)
            point = CGPoint(x: mix(point.x, key.x, f), y: mix(point.y, 1 - key.y, f))
        }
        return (min(4, max(1, zoom)), CGPoint(x: max(0, min(1, point.x)), y: max(0, min(1, point.y))))
    }

    func frame(_ original: CIImage, size: CGSize, time: Double, cameraImage: CIImage? = nil) -> CIImage {
        let canvas = CGRect(origin: .zero, size: size)
        let edge = min(size.width, size.height)
        let inset = style.backdrop == .none && wallpaper == nil ? 0 : max(0, min(style.inset, 0.18))
        let available = canvas.insetBy(dx: size.width * inset, dy: size.height * inset)
        let sourceTime = sourceTime(at: time)
        // Masks and drawings follow the extended picture. Captions stay on the audio clock.
        let pictureTime: Double
        if let tail = videoTail, time >= tail.range.start.seconds {
            let start = tail.range.start.seconds
            let elapsed = (time - start) * tail.range.duration.seconds / tail.length.seconds
            pictureTime = self.sourceTime(at: start + elapsed)
        } else {
            pictureTime = sourceTime
        }
        let image = annotate(original, sourceTime: pictureTime)
        let fit = min(available.width / image.extent.width, available.height / image.extent.height)
        let fitted = CGSize(width: image.extent.width * fit, height: image.extent.height * fit)
        // For tall delivery canvases, keep an overview above a second, closer view.
        // Both layers are sampled from the same already masked and annotated frame.
        let stacked = style.detailPanel == true && fitted.height < canvas.height * 0.46
        let overview = CGRect(
            x: available.midX - fitted.width / 2,
            y: available.maxY - fitted.height - edge * 0.035, width: fitted.width, height: fitted.height)
        let window: CGRect
        if stacked {
            let bottom = canvas.height * (style.showCaptions && !captions.isEmpty ? 0.18 : 0.065)
            window = CGRect(
                x: overview.minX, y: bottom, width: overview.width,
                height: overview.minY - edge * 0.044 - bottom)
        } else {
            window = CGRect(
                x: available.midX - fitted.width / 2, y: available.midY - fitted.height / 2,
                width: fitted.width, height: fitted.height)
        }
        let (zoom, focus) = camera(at: time)
        let scale =
            stacked ? max(fit * 1.35, window.height / image.extent.height) * (1 + (zoom - 1) * 0.55) : fit * zoom
        let scaledWidth = image.extent.width * scale
        let scaledHeight = image.extent.height * scale
        let x = window.minX - (scaledWidth - window.width) * focus.x
        let y = window.minY - (scaledHeight - window.height) * focus.y
        let transform = CGAffineTransform(
            a: scale, b: 0, c: 0, d: scale,
            tx: x - image.extent.minX * scale, ty: y - image.extent.minY * scale)
        var result = image.clampedToExtent().transformed(by: transform).cropped(to: window)
        let pointer = pointer(at: time)
        if let pointer, cursor?.magnify == true {
            let center = CGPoint(x: x + scaledWidth * pointer.x, y: y + scaledHeight * (1 - pointer.y))
            result = CursorPath.lens(
                on: result, at: center, radius: min(window.height, window.width) * 0.145, opacity: pointer.opacity)
        }
        if let pointer, style.showHalo {
            let center = CGPoint(
                x: x + scaledWidth * pointer.x,
                y: y + scaledHeight * (1 - pointer.y))
            let rgb: (CGFloat, CGFloat, CGFloat)
            switch style.pointerColor ?? .gold {
            case .gold: rgb = (1, 0.85, 0.36)
            case .violet: rgb = (0.65, 0.48, 1)
            case .mint: rgb = (0.12, 1, 0.78)
            case .white: rgb = (1, 1, 1)
            }
            let tint = CIColor(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: pointer.opacity * 0.32)
            let gradient = CIFilter.radialGradient()
            gradient.center = center
            gradient.radius0 = Float(edge * 0.022 * (style.pointerScale ?? 1))
            gradient.radius1 = Float(edge * 0.032 * (style.pointerScale ?? 1))
            gradient.color0 = tint
            gradient.color1 = .clear
            if let glow = gradient.outputImage { result = glow.composited(over: result).cropped(to: window) }
        }
        if style.showClicks, cursor?.feedback != .press, let stamp = Self.ring {
            let first = clicks.lowerIndex { $0.time > time - 0.55 }
            for click in clicks[first...] {
                let age = time - click.time
                if age < 0 { break }
                if age >= 0.55 { continue }
                let fade = 1 - age / 0.55
                let scale = edge * (style.pointerScale ?? 1) * (0.025 + 0.058 * (1 - fade * fade)) / stamp.extent.width
                let point = CGPoint(x: x + scaledWidth * click.x, y: y + scaledHeight * (1 - click.y))
                let pulse = stamp.transformed(
                    by: CGAffineTransform(translationX: point.x, y: point.y)
                        .scaledBy(x: scale, y: scale)
                )
                .applyingFilter("CIColorMatrix", parameters: ["inputAVector": CIVector(x: 0, y: 0, z: 0, w: fade)])
                result = pulse.composited(over: result).cropped(to: window)
            }
        }
        if let cursor, let pointer, let stamp {
            let i = clicks.lowerIndex { $0.time > time }
            let age = i == 0 ? 1 : time - clicks[i - 1].time
            let press =
                style.showClicks && cursor.feedback != .ripple && age < 0.24
                ? 1 - 0.25 * sin(.pi * age / 0.24) : 1
            let size = min(edge, window.height, window.width) * 0.046 * min(3, max(0.5, cursor.scale)) * press / 120
            let center = CGPoint(x: x + scaledWidth * pointer.x, y: y + scaledHeight * (1 - pointer.y))
            let arrow = stamp.transformed(
                by: CGAffineTransform(translationX: center.x, y: center.y).scaledBy(x: size, y: size)
            )
            .applyingFilter(
                "CIColorMatrix", parameters: ["inputAVector": CIVector(x: 0, y: 0, z: 0, w: pointer.opacity)])
            result = arrow.composited(over: result).cropped(to: window)
        }
        let key = "\(size.width)x\(size.height)"
        if inset > 0 || !window.equalTo(canvas) || wallpaper != nil {
            let radius = min(edge * (style.cornerRadius ?? 0.018), edge * inset)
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
        if stacked {
            let overviewImage = place(
                image.transformed(by: .init(scaleX: fit, y: fit)), x: overview.minX, y: overview.minY)
            let mask = CIFilter.roundedRectangleGenerator()
            mask.extent = overview
            mask.radius = Float(min(edge * (style.cornerRadius ?? 0.018), edge * inset))
            mask.color = .white
            if let shape = mask.outputImage {
                result = overviewImage.applyingFilter(
                    "CIBlendWithAlphaMask",
                    parameters: [kCIInputBackgroundImageKey: result, kCIInputMaskImageKey: shape])
            }
        }
        if let cameraImage, style.showCamera != false {
            result = cameraOverlay(cameraImage, canvas: canvas, time: time).composited(over: result)
        }
        if let logo {
            let maxSize = edge * 0.18
            let scale = maxSize / max(logo.extent.width, logo.extent.height)
            let mark = logo.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            result = place(
                mark, x: size.width - edge * 0.04 - mark.extent.width, y: size.height - edge * 0.04 - mark.extent.height
            ).composited(over: result)
        }
        if let text = style.brand, !text.isEmpty,
            let brand = cached(
                "brand-\(key)", make: { Self.caption(text, in: canvas, style: VideoStyle(), factor: 0.68) })
        {
            result = place(brand, x: edge * 0.04, y: size.height - edge * 0.04 - brand.extent.height).composited(
                over: result)
        }
        if style.showShortcuts != false,
            let keyHit = shortcuts.last(where: { $0.start <= sourceTime && sourceTime < $0.end }),
            let badge = cached(
                "shortcut-\(key)-\(keyHit.text)",
                make: { Self.caption(keyHit.text, in: canvas, style: VideoStyle(), factor: 0.88) })
        {
            result = place(badge, x: edge * 0.04, y: edge * 0.18).composited(over: result)
        }
        let i = captions.lowerIndex { $0.start > sourceTime } - 1
        if style.showCaptions, i >= 0, sourceTime < captions[i].end {
            let line = captions[i]
            if var overlay = cached(
                "caption-\(key)-\(line.start)-\(line.text)", make: { Self.caption(line.text, in: canvas, style: style) }
            ) {
                if stacked {
                    let offset = max(0, (window.minY - overlay.extent.height) / 2 - overlay.extent.minY)
                    overlay = overlay.transformed(by: .init(translationX: 0, y: offset))
                }
                if style.animateCaptions == true {
                    let alpha = min(1, max(0, min(sourceTime - line.start, line.end - sourceTime) / 0.14))
                    overlay = overlay.transformed(by: .init(translationX: 0, y: -edge * 0.02 * (1 - alpha)))
                        .applyingFilter(
                            "CIColorMatrix", parameters: ["inputAVector": CIVector(x: 0, y: 0, z: 0, w: alpha)])
                }
                result = overlay.composited(over: result)
            }
        }
        return BrandOverlay.apply(to: result.cropped(to: canvas), edit: edit, sourceTime: sourceTime).cropped(
            to: canvas)
    }

    private func cached(_ key: String, make: () -> CIImage?) -> CIImage? {
        // A worker pool can ask for the first frame concurrently. Share the large backdrop bitmap.
        cacheLock.lock()
        defer { cacheLock.unlock() }
        if let image = art.object(forKey: key as NSString) { return image }
        guard let image = make() else { return nil }
        art.setObject(image, forKey: key as NSString, cost: Int(image.extent.width * image.extent.height * 4))
        return image
    }

    static func bitmap(_ size: CGSize, draw: (CGContext) -> Void) -> CIImage? {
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
            if let wallpaper {
                let scale = max(canvas.width / wallpaper.extent.width, canvas.height / wallpaper.extent.height)
                let art = wallpaper.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
                let positioned = place(
                    art, x: canvas.midX - art.extent.width / 2, y: canvas.midY - art.extent.height / 2)
                if let bitmap = Self.context.createCGImage(positioned, from: canvas) {
                    context.draw(bitmap, in: canvas)
                }
            }
            context.setShadow(
                offset: CGSize(width: 0, height: -radius * 0.8), blur: radius * 2,
                color: CGColor(gray: 0, alpha: style.shadowStrength ?? 0.58))
            context.setFillColor(CGColor(gray: 0, alpha: 1))
            context.addPath(CGPath(roundedRect: window, cornerWidth: radius, cornerHeight: radius, transform: nil))
            context.fillPath()
            if let width = style.border, width > 0 {
                context.setShadow(offset: .zero, blur: 0, color: nil)
                context.setLineWidth(width * min(canvas.width, canvas.height) * 2)
                context.setStrokeColor(CGColor(gray: 1, alpha: 0.85))
                context.addPath(CGPath(roundedRect: window, cornerWidth: radius, cornerHeight: radius, transform: nil))
                context.strokePath()
            }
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
    private static func caption(_ text: String, in window: CGRect, style: VideoStyle, factor: Double = 1) -> CIImage? {
        let size = window.size
        let short = min(size.width, size.height)
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        var em = short * 0.048 * (style.captionScale ?? 1) * factor
        var lines: [CTLine] = []
        var width = CGFloat.zero
        repeat {
            lines.removeAll()
            width = 0
            let font = CTFontCreateWithName((style.captionFace ?? .sans).rawValue as CFString, em, nil)
            let string = NSAttributedString(
                string: value,
                attributes: [
                    .init(kCTFontAttributeName as String): font,
                    .init(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1),
                    .init(kCTStrokeColorAttributeName as String): CGColor(gray: 0, alpha: 1),
                    .init(kCTStrokeWidthAttributeName as String): style.captionOutline == true ? -3.5 : 0,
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
            context.setFillColor(CGColor(gray: 0.035, alpha: style.captionPlate ?? 0.84))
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

extension RenderScene {
    static let context = CIContext(options: [.cacheIntermediates: false])

    private func place(_ image: CIImage, x: Double, y: Double) -> CIImage {
        image.transformed(by: .init(translationX: x - image.extent.minX, y: y - image.extent.minY))
    }

    func annotate(_ original: CIImage, sourceTime: Double) -> CIImage {
        let bounds = original.extent
        var image = original
        func point(_ p: CGPoint) -> CGPoint {
            CGPoint(x: p.x * bounds.width, y: (1 - p.y) * bounds.height)
        }
        for (i, drawing) in drawings.enumerated() where drawing.start <= sourceTime && sourceTime < drawing.end {
            guard let first = drawing.points.first, let last = drawing.points.last else { continue }
            let a = point(first)
            let b = point(last)
            let rect = CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
            if drawing.kind == .blur {
                let area = rect.offsetBy(dx: bounds.minX, dy: bounds.minY).intersection(bounds)
                if area.width > 0, area.height > 0 {
                    let blur = image.cropped(to: area).clampedToExtent().applyingGaussianBlur(sigma: 22).cropped(
                        to: area)
                    image = blur.composited(over: image)
                }
                continue
            }
            let key = "draw-\(i)-\(bounds.width)-\(bounds.height)"
            if let art = cached(
                key,
                make: {
                    Self.bitmap(bounds.size) { cg in
                        let unit = min(bounds.width, bounds.height) / 540
                        cg.setLineCap(.round)
                        cg.setLineJoin(.round)
                        cg.setLineWidth(3.5 * unit)
                        cg.setStrokeColor(CGColor(srgbRed: 1, green: 0.28, blue: 0.29, alpha: 1))
                        switch drawing.kind {
                        case .pen:
                            cg.addLines(between: drawing.points.map(point))
                            cg.strokePath()
                        case .arrow:
                            cg.move(to: a)
                            cg.addLine(to: b)
                            let angle = atan2(b.y - a.y, b.x - a.x)
                            for delta in [-0.5, 0.5] {
                                cg.move(to: b)
                                cg.addLine(
                                    to: CGPoint(
                                        x: b.x - 17 * unit * cos(angle + delta), y: b.y - 17 * unit * sin(angle + delta)
                                    ))
                            }
                            cg.strokePath()
                        case .box: cg.stroke(rect)
                        case .spotlight:
                            cg.setFillColor(CGColor(gray: 0, alpha: 0.64))
                            cg.fill(CGRect(origin: .zero, size: bounds.size))
                            cg.clear(rect)
                        case .blur: break
                        }
                    }
                })
            {
                image = place(art, x: bounds.minX, y: bounds.minY).composited(over: image)
            }
        }
        // Blur in source pixels before camera movement and output scaling.
        for mask in masks where mask.start <= sourceTime && sourceTime < mask.end {
            let area = mask.area(at: sourceTime)
            let rect = CGRect(
                x: bounds.minX + area.minX * bounds.width, y: bounds.maxY - area.maxY * bounds.height,
                width: area.width * bounds.width, height: area.height * bounds.height
            )
            .insetBy(dx: -2, dy: -2).integral.intersection(bounds)
            guard !rect.isNull && !rect.isEmpty else { continue }
            if mask.effect == .gaussian {
                image = Self.concealText(in: image, area: rect)
            } else {
                image = CIImage(color: .black).cropped(to: rect).composited(over: image)
            }
        }
        return image
    }

    /// Blur every pixel inside the detection. Feather only outside the padded rectangle.
    /// Scale the radius with the line height so the same text stays soft on Retina captures.
    static func concealText(in image: CIImage, area: CGRect) -> CIImage {
        let edge = min(area.width, area.height)
        let sigma = max(10, edge * 0.54)
        let feather = min(16, max(2, edge * 0.15))
        let outer = area.insetBy(dx: -3 * feather, dy: -3 * feather).integral.intersection(image.extent)
        let softened = image.cropped(to: outer).clampedToExtent().applyingGaussianBlur(sigma: sigma).cropped(to: outer)
        let core = CIImage(color: .white).cropped(to: area)
        let ramp = area.insetBy(dx: -feather, dy: -feather)
        let halo = CIImage(color: .white).cropped(to: ramp).applyingGaussianBlur(sigma: feather).cropped(to: outer)
        let mask = core.composited(over: halo)
        return softened.applyingFilter(
            "CIBlendWithAlphaMask",
            parameters: [
                kCIInputMaskImageKey: mask, kCIInputBackgroundImageKey: image,
            ]
        ).cropped(to: image.extent)
    }

    private func cameraOverlay(_ input: CIImage, canvas: CGRect, time: Double) -> CIImage {
        let edge = min(canvas.width, canvas.height)
        let width = edge * max(0.12, min(0.62, style.cameraSize ?? 0.30))
        let circle = style.cameraCircle != false
        let height = circle ? width : width * 0.65
        let corner = style.cameraCorner ?? .bottomRight
        let left = corner == .topLeft || corner == .bottomLeft
        let top = corner == .topRight || corner == .topLeft
        let margin = edge * 0.04
        let frame = CGRect(
            x: left ? margin : canvas.width - width - margin,
            y: top ? canvas.height - height - margin : margin, width: width, height: height)
        let scale = max(width / input.extent.width, height / input.extent.height)
        var camera = input.transformed(by: .init(scaleX: scale, y: scale))
        camera = place(camera, x: frame.midX - camera.extent.width / 2, y: frame.midY - camera.extent.height / 2)
            .cropped(to: frame)
        let effect = style.cameraEffect ?? .plain
        if effect != .plain {
            // Reuse a local foreground mask for neighboring frames, never a decoded camera frame.
            let key = "person-\(Int(time*15))-\(frame.width)"
            if let mask = cached(
                key,
                make: {
                    let request = VNGeneratePersonSegmentationRequest()
                    request.qualityLevel = .balanced
                    request.outputPixelFormat = kCVPixelFormatType_OneComponent8
                    let handler = VNImageRequestHandler(ciImage: input, options: [:])
                    guard (try? handler.perform([request])) != nil, let buffer = request.results?.first?.pixelBuffer
                    else { return nil }
                    let result = CIImage(cvPixelBuffer: buffer)
                    let scaled = result.transformed(
                        by: .init(
                            scaleX: input.extent.width * scale / result.extent.width,
                            y: input.extent.height * scale / result.extent.height))
                    return place(
                        scaled, x: frame.midX - scaled.extent.width / 2, y: frame.midY - scaled.extent.height / 2
                    ).cropped(to: frame)
                })
            {
                let background =
                    effect == .blur
                    ? camera.clampedToExtent().applyingGaussianBlur(sigma: 16).cropped(to: frame)
                    : CIImage(color: .clear).cropped(to: frame)
                camera = camera.applyingFilter(
                    "CIBlendWithMask",
                    parameters: [
                        kCIInputBackgroundImageKey: background, kCIInputMaskImageKey: mask,
                    ])
            } else {
                // A failed segmentation must not reveal the real room.
                return CIImage(color: .clear).cropped(to: frame)
            }
        }
        let mask = CIFilter.roundedRectangleGenerator()
        mask.extent = frame
        mask.radius = Float(circle ? width / 2 : width * 0.09)
        mask.color = .white
        guard let output = mask.outputImage else { return camera }
        return camera.applyingFilter(
            "CIBlendWithAlphaMask",
            parameters: [
                kCIInputBackgroundImageKey: CIImage(color: .clear).cropped(to: frame), kCIInputMaskImageKey: output,
            ]
        ).cropped(to: frame)
    }
}
