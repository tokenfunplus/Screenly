import AVFoundation
import CoreImage

/// A composition owns its scene. Two projects can therefore play or export concurrently
/// without sharing mutable animation state or decoding an entire camera sidecar into RAM.
final class FrameInstruction: NSObject, AVVideoCompositionInstructionProtocol, @unchecked Sendable {
    let timeRange: CMTimeRange
    let enablePostProcessing = false
    let containsTweening = true
    let passthroughTrackID: CMPersistentTrackID = kCMPersistentTrackID_Invalid
    let requiredSourceTrackIDs: [NSValue]?
    let screenID: CMPersistentTrackID
    let cameraID: CMPersistentTrackID?
    let screenTransform: CGAffineTransform
    let cameraTransform: CGAffineTransform
    let scene: RenderScene

    init(scene: RenderScene, duration: CMTime, screen: AVCompositionTrack, camera: AVCompositionTrack?) {
        self.scene = scene
        self.timeRange = CMTimeRange(start: .zero, duration: duration)
        screenID = screen.trackID
        screenTransform = screen.preferredTransform
        cameraID = camera?.trackID
        cameraTransform = camera?.preferredTransform ?? .identity
        requiredSourceTrackIDs = [screen.trackID, camera?.trackID].compactMap { $0 }.map { NSNumber(value: $0) }
    }
}

final class RenderCompositor: NSObject, AVVideoCompositing, @unchecked Sendable {
    var sourcePixelBufferAttributes: [String: any Sendable]? {
        [
            kCVPixelBufferPixelFormatTypeKey as String: [
                kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
                kCVPixelFormatType_32BGRA,
            ], kCVPixelBufferMetalCompatibilityKey as String: true,
        ]
    }

    var requiredPixelBufferAttributesForRenderContext: [String: any Sendable] {
        [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ]
    }

    func renderContextChanged(_ newRenderContext: AVVideoCompositionRenderContext) {}

    private func upright(_ pixels: CVPixelBuffer, _ transform: CGAffineTransform) -> CIImage {
        // The track matrix is expressed in top-left coordinates. Core Image uses bottom-left.
        let image = CIImage(cvPixelBuffer: pixels)
        let oriented = image.transformed(
            by: CGAffineTransform(
                a: transform.a, b: -transform.b, c: -transform.c, d: transform.d, tx: 0, ty: 0))
        return oriented.transformed(by: .init(translationX: -oriented.extent.minX, y: -oriented.extent.minY))
    }

    func startRequest(_ request: AVAsynchronousVideoCompositionRequest) {
        autoreleasepool {
            guard let step = request.videoCompositionInstruction as? FrameInstruction,
                let screen = request.sourceFrame(byTrackID: step.screenID),
                let destination = request.renderContext.newPixelBuffer()
            else {
                request.finish(with: RenderError.noVideo)
                return
            }
            let camera = step.cameraID.flatMap { request.sourceFrame(byTrackID: $0) }
                .map { upright($0, step.cameraTransform) }
            let image = step.scene.frame(
                upright(screen, step.screenTransform), size: request.renderContext.size,
                time: request.compositionTime.seconds, cameraImage: camera)
            RenderScene.context.render(
                image, to: destination, bounds: image.extent, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
            request.finish(withComposedVideoFrame: destination)
        }
    }
}
