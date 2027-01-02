import CoreImage.CIFilterBuiltins
import Foundation

/// The source movie remains cursor-free. These settings affect preview and rendered delivery.
public struct CursorStyle: Codable, Equatable, Sendable {
    public enum Shape: String, CaseIterable, Codable, Sendable {
        case arrow = "Arrow cursor"
        case dot = "Dot cursor"
        case hidden = "Hidden cursor"
    }
    public enum Feedback: String, CaseIterable, Codable, Sendable {
        case ripple = "Ripple"
        case press = "Press"
        case both = "Ripple and press"
    }
    public var shape: Shape = .arrow
    public var feedback: Feedback = .both
    public var scale = 1.0
    public var smoothing = 0.72
    public var hideIdle = true
    public var magnify = false
    public var color: PointerColor = .white
    public init() {}
}

enum CursorPath {
    /// Centered filtering removes hand tremor. Pin click samples and both sides of a pause.
    static func smoothed(_ samples: [PointerSample], clicks: [PointerSample], strength: Double) -> [PointerSample] {
        let strength = min(1, max(0, strength))
        guard strength > 0, samples.count > 2 else { return samples }
        var result = samples
        var click = 0
        for i in 1..<(samples.count - 1) {
            let p = samples[i]
            while click < clicks.count && clicks[click].time < p.time - 0.001 { click += 1 }
            if click < clicks.count && abs(clicks[click].time - p.time) <= 0.001 { continue }
            let a = samples[i - 1]
            let b = samples[i + 1]
            guard p.x >= 0, a.x >= 0, b.x >= 0, p.time - a.time < 0.14, b.time - p.time < 0.14,
                a.time < p.time, p.time < b.time
            else { continue }
            let f = (p.time - a.time) / (b.time - a.time)
            func blend(_ a: Double, _ x: Double, _ b: Double) -> Double {
                x + (a + (b - a) * f - x) * (0.6 * strength)
            }
            result[i] = .init(time: p.time, x: blend(a.x, p.x, b.x), y: blend(a.y, p.y, b.y))
        }
        return result
    }

    /// Cubic Bezier interpolation with monotone controls prevents overshooting the target.
    static func interpolate(_ samples: [PointerSample], index i: Int, at fraction: Double, strength: Double) -> CGPoint
    {
        let a = samples[i]
        let b = samples[i + 1]
        let c = i > 0 && samples[i - 1].x >= 0 && a.time - samples[i - 1].time < 0.14 ? samples[i - 1] : a
        let d =
            i + 2 < samples.count && samples[i + 2].x >= 0 && samples[i + 2].time - b.time < 0.14 ? samples[i + 2] : b
        let strength = min(1, max(0, strength))
        let t = min(1, max(0, fraction))
        let u = 1 - t
        func axis(_ c: Double, _ a: Double, _ b: Double, _ d: Double) -> Double {
            let lo = min(a, b)
            let hi = max(a, b)
            let left = min(hi, max(lo, a + (b - c) / 6))
            let right = min(hi, max(lo, b - (d - a) / 6))
            let curve = u * u * u * a + 3 * t * u * u * left + 3 * t * t * u * right + t * t * t * b
            let linear = a + t * (b - a)
            return linear + strength * (curve - linear)
        }
        return CGPoint(x: axis(c.x, a.x, b.x, d.x), y: axis(c.y, a.y, b.y, d.y))
    }

    static func stamp(_ style: CursorStyle) -> CIImage? {
        guard style.shape != .hidden else { return nil }
        let image = RenderScene.bitmap(CGSize(width: 128, height: 156)) { context in
            context.translateBy(x: 24, y: 132)
            context.setLineJoin(.round)
            context.setLineWidth(8)
            context.setStrokeColor(CGColor(gray: 0.055, alpha: 0.95))
            let rgb: (CGFloat, CGFloat, CGFloat)
            switch style.color {
            case .gold: rgb = (1, 0.82, 0.29)
            case .white: rgb = (1, 1, 1)
            case .mint: rgb = (0.17, 1, 0.73)
            case .violet: rgb = (0.70, 0.55, 1)
            }
            context.setFillColor(CGColor(srgbRed: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1))
            if style.shape == .dot {
                context.addEllipse(in: CGRect(x: -19, y: -19, width: 38, height: 38))
            } else {
                context.move(to: .zero)
                for point in [
                    CGPoint(x: 3, y: -102), CGPoint(x: 28, y: -79), CGPoint(x: 47, y: -119), CGPoint(x: 67, y: -109),
                    CGPoint(x: 47, y: -70), CGPoint(x: 82, y: -68),
                ] {
                    context.addLine(to: point)
                }
                context.closePath()
            }
            context.drawPath(using: .fillStroke)
        }
        return image?.transformed(by: .init(translationX: -24, y: -132))
    }

    /// Magnify only the already redacted picture, before cursor and caption overlays.
    static func lens(on image: CIImage, at center: CGPoint, radius: Double, opacity: Double) -> CIImage {
        guard image.extent.contains(center), radius > 1 else { return image }
        let enlarged = image.transformed(
            by: CGAffineTransform(translationX: center.x, y: center.y)
                .scaledBy(x: 1.85, y: 1.85).translatedBy(x: -center.x, y: -center.y))
        let edge = CIFilter.radialGradient()
        edge.center = center
        edge.radius0 = Float(radius - 1)
        edge.radius1 = Float(radius)
        edge.color0 = .white
        edge.color1 = .clear
        guard let border = edge.outputImage else { return image }
        let mask = CIFilter.radialGradient()
        mask.center = center
        mask.radius0 = Float(max(0, radius - 3))
        mask.radius1 = Float(max(1, radius - 2))
        mask.color0 = edge.color0
        mask.color1 = .clear
        guard let aperture = mask.outputImage else { return image }
        let blend = CIFilter.blendWithAlphaMask()
        blend.inputImage = enlarged
        blend.maskImage = aperture.cropped(to: image.extent)
        blend.backgroundImage = border.cropped(to: image.extent)
        guard let layer = blend.outputImage else { return image }
        let fade = layer.applyingFilter(
            "CIColorMatrix", parameters: ["inputAVector": CIVector(x: 0, y: 0, z: 0, w: opacity)])
        return fade.composited(over: image).cropped(to: image.extent)
    }
}
