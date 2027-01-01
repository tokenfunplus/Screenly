import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Match the viewfinder in the window header at every macOS icon size.
func draw(_ size: Int, to file: URL) {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    let shape = CGPath(
        roundedRect: CGRect(x: 99, y: 99, width: 826, height: 826),
        cornerWidth: 192, cornerHeight: 192, transform: nil)
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -14 * CGFloat(size) / 1024), blur: 24 * CGFloat(size) / 1024,
        color: CGColor(gray: 0, alpha: 0.35))
    ctx.addPath(shape)
    ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(shape)
    ctx.clip()
    let colors = [
        CGColor(srgbRed: 0.81, green: 0.72, blue: 1, alpha: 1),
        CGColor(srgbRed: 0.52, green: 0.39, blue: 0.97, alpha: 1),
        CGColor(srgbRed: 0.27, green: 0.12, blue: 0.79, alpha: 1),
    ]
    let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)!
    ctx.drawLinearGradient(
        gradient, start: CGPoint(x: 240, y: 930), end: CGPoint(x: 760, y: 110),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    ctx.translateBy(x: 512, y: 512)
    ctx.setStrokeColor(CGColor(gray: 1, alpha: 1))
    ctx.setFillColor(CGColor(gray: 1, alpha: 1))
    ctx.setLineWidth(60)
    ctx.setLineCap(.round)
    ctx.setShadow(
        offset: CGSize(width: 0, height: -6 * CGFloat(size) / 1024), blur: 15 * CGFloat(size) / 1024,
        color: CGColor(gray: 0, alpha: 0.2))
    for _ in 0..<4 {
        ctx.move(to: CGPoint(x: -256, y: 110))
        ctx.addArc(tangent1End: CGPoint(x: -256, y: 256), tangent2End: CGPoint(x: -110, y: 256), radius: 89)
        ctx.addLine(to: CGPoint(x: -110, y: 256))
        ctx.strokePath()
        ctx.rotate(by: .pi / 2)
    }
    ctx.fillEllipse(in: CGRect(x: -137, y: -137, width: 274, height: 274))
    let output = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(output, ctx.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(output))
}

let url = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(size)x\(size)" + (scale == 1 ? "" : "@2x") + ".png"
        draw(size * scale, to: url.appendingPathComponent(name))
    }
}
