import AVFoundation

/// Use one aspect-fit canvas for the new source and exactly the same normalized
/// placement for masks, guide targets, pointer positions and drawings.
final class ClipMedia {
    private let picture = AVMutableComposition()
    private let sound = AVMutableComposition()
    private let camera = AVMutableComposition()
    private var cameraTrack: AVMutableCompositionTrack?
    private var tracks = [Int: AVMutableCompositionTrack]()
    private var instructions = [AVMutableVideoCompositionInstruction]()
    private var canvas = CGSize.zero
    private(set) var fps = 30
    private(set) var elapsed = CMTime.zero
    private var sources = [URL: AVURLAsset]()

    private func asset(_ file: URL) throws -> AVURLAsset {
        guard file.isFileURL else { throw CocoaError(.fileReadUnsupportedScheme) }
        if let result = sources[file] { return result }
        let result = AVURLAsset(url: file, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        sources[file] = result
        return result
    }

    func add(_ clip: ProjectClip) async throws -> ClipPlacement {
        let source = try asset(clip.project.edit.source)
        let duration = try await source.load(.duration).seconds
        guard abs(duration - clip.project.edit.duration) < 0.01,
            let track = try await source.loadTracks(withMediaType: .video).first,
            let video = picture.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
        else { throw RenderError.noVideo }
        let size = try await track.load(.naturalSize)
        let transform = try await track.load(.preferredTransform)
        let bounds = CGRect(origin: .zero, size: size).applying(transform).standardized
        guard bounds.width > 0, bounds.height > 0 else { throw RenderError.noVideo }
        if canvas == .zero { canvas = RecordingResolution.retina.size(for: bounds.size) }
        let scale = min(canvas.width / bounds.width, canvas.height / bounds.height)
        let x = (canvas.width - bounds.width * scale) / 2
        let y = (canvas.height - bounds.height * scale) / 2
        let fit = transform.concatenating(CGAffineTransform(translationX: -bounds.minX, y: -bounds.minY))
            .concatenating(CGAffineTransform(scaleX: scale, y: scale))
            .concatenating(CGAffineTransform(translationX: x, y: y))
        let rect = CGRect(
            x: x / canvas.width, y: y / canvas.height, width: bounds.width * scale / canvas.width,
            height: bounds.height * scale / canvas.height)
        let requested = CMTimeRange(
            start: Renderer.mediaTime(clip.range.start), end: Renderer.mediaTime(clip.range.end))
        let visible = requested.intersection(try await track.load(.timeRange))
        guard visible.isValid, !visible.isEmpty else { throw RenderError.noVideo }
        let placement = ClipPlacement(clip: clip, start: elapsed.seconds, rect: rect)
        // Screen recordings may end with a few ms of audio padding.
        try video.insertTimeRange(visible, of: track, at: elapsed)
        if visible.duration != requested.duration {
            video.scaleTimeRange(.init(start: elapsed, duration: visible.duration), toDuration: requested.duration)
        }
        let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: video)
        layer.setTransform(fit, at: elapsed)
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: elapsed, duration: requested.duration)
        instruction.layerInstructions = [layer]
        instructions.append(instruction)
        let rate = try await track.load(.nominalFrameRate)
        if rate > 30 || clip.project.edit.capture?.fps == 60 { fps = 60 }

        for (index, audio) in try await source.loadTracks(withMediaType: .audio).enumerated() {
            let overlap = requested.intersection(try await audio.load(.timeRange))
            guard overlap.isValid, !overlap.isEmpty else { continue }
            if tracks[index] == nil {
                tracks[index] = sound.addMutableTrack(
                    withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
            }
            guard let target = tracks[index] else { throw CaptureIssue.device }
            try target.insertTimeRange(overlap, of: audio, at: elapsed + (overlap.start - requested.start))
        }
        if let url = clip.project.edit.capture?.camera {
            let capture = try asset(url)
            guard let cam = try await capture.loadTracks(withMediaType: .video).first else { throw RenderError.camera }
            let range = requested.intersection(try await cam.load(.timeRange))
            if range.isValid, !range.isEmpty {
                if cameraTrack == nil {
                    cameraTrack = camera.addMutableTrack(
                        withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
                    cameraTrack?.preferredTransform = try await cam.load(.preferredTransform)
                }
                guard let cameraTrack else { throw RenderError.camera }
                try cameraTrack.insertTimeRange(range, of: cam, at: elapsed + (range.start - requested.start))
            }
        }
        elapsed = elapsed + requested.duration
        return placement
    }

    func finish(_ output: URL) async throws -> URL? {
        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = canvas
        videoComposition.frameDuration = CMTime(value: 1, timescale: CMTimeScale(fps))
        videoComposition.instructions = instructions
        guard let render = AVAssetExportSession(asset: picture, presetName: AVAssetExportPresetHighestQuality) else {
            throw RenderError.unsupported
        }
        render.videoComposition = videoComposition
        let temp = output.deletingLastPathComponent().appendingPathComponent("Screen.mov")
        try await render.export(to: temp, as: .mov)
        try Task.checkCancellation()
        // Pass the original sound tracks through separately so system audio
        // and microphone levels remain adjustable after rearranging clips.
        let frameSource = AVURLAsset(url: temp)
        guard let video = try await frameSource.loadTracks(withMediaType: .video).first,
            let target = sound.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
        else { throw RenderError.noVideo }
        let range = try await video.load(.timeRange)
        try target.insertTimeRange(
            CMTimeRange(start: range.start, duration: min(range.duration, elapsed)), of: video, at: .zero)
        if range.duration < elapsed {
            target.scaleTimeRange(.init(start: .zero, duration: range.duration), toDuration: elapsed)
        }
        try await write(sound, to: output)
        try FileManager.default.removeItem(at: temp)
        if cameraTrack != nil {
            let sidecar = output.deletingPathExtension().appendingPathExtension("camera.mov")
            try await write(camera, to: sidecar)
            return sidecar
        }
        return nil
    }

    private func write(_ timeline: AVMutableComposition, to url: URL) async throws {
        guard let export = AVAssetExportSession(asset: timeline, presetName: AVAssetExportPresetPassthrough) else {
            throw RenderError.unsupported
        }
        try await export.export(to: url, as: .mov)
    }
}
