import AVFoundation
import ImageIO
import UniformTypeIdentifiers

public enum Renderer {
    public static let gifLimit: Double = 30

    struct Movie {
        let asset: AVMutableComposition
        let video: AVMutableVideoComposition
        let mix: AVAudioMix?
    }

    @MainActor
    public static func playerItem(for edit: Edit) async throws -> AVPlayerItem {
        let movie = try await prepare(edit, options: previewOptions(edit))
        let player = AVPlayerItem(asset: movie.asset)
        player.videoComposition = movie.video
        player.audioMix = movie.mix
        return player
    }

    /// The destination must be a new file. Incomplete exports are discarded.
    public static func export(
        _ edit: Edit, to url: URL, options: DeliveryOptions = .init(), progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        let ext = url.pathExtension.lowercased()
        guard ext == "gif" || ext == "mp4" else { throw RenderError.unsupported }
        guard ext != "gif" || edit.outputDuration <= gifLimit else { throw RenderError.gifLength }
        guard !FileManager.default.fileExists(atPath: url.path) else { throw CocoaError(.fileWriteFileExists) }
        try Task.checkCancellation()
        let movie = try await prepare(
            edit, options: ext == "gif" ? DeliveryOptions(longEdge: 720, frameRate: 10) : options)
        do {
            if ext == "gif" {
                try await exportGIF(movie, to: url, progress: progress)
            } else {
                if options.megabits > 0 {
                    try await encodeMP4(movie, to: url, options: options, progress: progress)
                } else {
                    try await exportMP4(movie, to: url, options: options, progress: progress)
                }
            }
            try Task.checkCancellation()
            progress(1)
        } catch {
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }

    /// A single timeline serves both playback and export. Insert the whole asset so separate
    /// microphone and system recordings retain their original offsets across every cut.
    private static func prepare(_ edit: Edit, options: DeliveryOptions) async throws -> Movie {
        let source = AVURLAsset(url: edit.source, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        let kept = edit.playbackRanges
        guard !kept.isEmpty, let track = try await source.loadTracks(withMediaType: .video).first else {
            throw RenderError.noVideo
        }
        let timeline = AVMutableComposition()
        let end = try await source.load(.duration)
        for segment in kept {
            let span = segment.span
            let cursor = mediaTime(segment.outputStart)
            try Task.checkCancellation()
            let range = CMTimeRange(
                start: CMTime(seconds: span.start, preferredTimescale: 60_000),
                end: min(end, CMTime(seconds: span.end, preferredTimescale: 60_000))
            )
            guard range.duration > .zero else { continue }
            try await timeline.insertTimeRange(range, of: source, at: cursor)
            let length = mediaTime(segment.outputEnd) - cursor
            if length != range.duration {
                timeline.scaleTimeRange(CMTimeRange(start: cursor, duration: range.duration), toDuration: length)
            }
        }
        guard let videoTrack = timeline.tracks(withMediaType: .video).first else { throw RenderError.noVideo }
        videoTrack.preferredTransform = try await track.load(.preferredTransform)
        // Whole-asset insertion can report the padded audio duration for the video
        // composition track. Use the original video range to locate the last real frame.
        let videoEnd = try await track.load(.timeRange).end.seconds
        let tail = kept.last.flatMap { videoTail(last: $0, videoEnd: videoEnd) }
        if let tail {
            let reported = videoTrack.timeRange.end
            if reported > tail.range.end {
                videoTrack.removeTimeRange(CMTimeRange(start: tail.range.end, end: reported))
            }
            videoTrack.scaleTimeRange(tail.range, toDuration: tail.length)
        }
        let mix = try await RenderAudio.install(edit: edit, on: timeline)
        if let camera = edit.capture?.camera {
            guard camera.isFileURL else { throw RenderError.camera }
            let asset = AVURLAsset(url: camera)
            if FileManager.default.fileExists(atPath: camera.path) {
                guard let sourceCamera = try await asset.loadTracks(withMediaType: .video).first,
                    let target = timeline.addMutableTrack(
                        withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
                else { throw RenderError.camera }
                target.preferredTransform = try await sourceCamera.load(.preferredTransform)
                let cameraRange = try await sourceCamera.load(.timeRange)
                for segment in kept {
                    let span = segment.span
                    let range = CMTimeRange(start: mediaTime(span.start), end: mediaTime(span.end))
                    let valid = range.intersection(cameraRange)
                    if !valid.isEmpty, valid.isValid {
                        let offset = mediaTime(segment.output(at: valid.start.seconds))
                        let length = mediaTime(segment.output(at: valid.end.seconds)) - offset
                        try target.insertTimeRange(valid, of: sourceCamera, at: offset)
                        if length != valid.duration {
                            target.scaleTimeRange(
                                CMTimeRange(start: offset, duration: valid.duration), toDuration: length)
                        }
                    }
                }
            } else if edit.style.showCamera != false {
                throw RenderError.camera
            }
        }
        let video = try await videoInstructions(timeline, edit: edit, options: options, tail: tail)
        return Movie(asset: timeline, video: video, mix: mix)
    }

    typealias VideoTail = (range: CMTimeRange, length: CMTime)

    /// Extend only a short visual tail to cover encoder padding. Leave the audio
    /// clock and all previous cuts in place, including a retimed final section.
    static func videoTail(last: PlaybackRange, videoEnd: Double) -> VideoTail? {
        let padding = last.span.end - videoEnd
        guard videoEnd > last.span.start, padding > 0, padding <= 0.1 else { return nil }
        let end = mediaTime(last.output(at: videoEnd))
        let target = mediaTime(last.outputEnd)
        let start = max(mediaTime(last.outputStart), end - mediaTime(0.08))
        guard start < end, end < target else { return nil }
        return (CMTimeRange(start: start, end: end), target - start)
    }

    static func mediaTime(_ seconds: Double) -> CMTime {
        CMTime(seconds: seconds, preferredTimescale: 60_000)
    }

    private static func previewOptions(_ edit: Edit) -> DeliveryOptions {
        DeliveryOptions(longEdge: 1920, frameRate: edit.capture?.fps == 60 ? 60 : 30)
    }

    /// Style changes do not replace AVPlayerItem, reread audio or rebuild the composition.
    @MainActor public static func updateVideo(_ item: AVPlayerItem, edit: Edit) async throws {
        guard let timeline = item.asset as? AVComposition else { throw RenderError.noVideo }
        let previous = item.videoComposition?.instructions.first as? FrameInstruction
        let instructions = try await videoInstructions(
            timeline, edit: edit, options: previewOptions(edit), tail: previous?.scene.videoTail)
        try Task.checkCancellation()
        item.videoComposition = instructions
    }

    private static func videoInstructions(
        _ timeline: AVComposition, edit: Edit, options: DeliveryOptions, tail: VideoTail?
    ) async throws -> AVMutableVideoComposition {
        let tracks = timeline.tracks(withMediaType: .video)
        guard let screen = tracks.first else { throw RenderError.noVideo }
        let camera = edit.capture?.camera == nil || edit.style.showCamera == false ? nil : tracks.dropFirst().last
        if edit.capture?.camera != nil, edit.style.showCamera != false, camera == nil { throw RenderError.camera }
        let size = try await screen.load(.naturalSize)
        let display = CGRect(origin: .zero, size: size).applying(screen.preferredTransform).standardized.size
        guard display.width > 0, display.height > 0 else { throw RenderError.noVideo }
        let effects = AVMutableVideoComposition()
        let duration = try await timeline.load(.duration)
        effects.instructions = [
            FrameInstruction(
                scene: RenderScene(edit, videoTail: tail), duration: duration, screen: screen, camera: camera)
        ]
        effects.customVideoCompositorClass = RenderCompositor.self
        effects.renderSize = options.renderSize(original: display, aspect: edit.style.aspect)
        effects.sourceTrackIDForFrameTiming = kCMPersistentTrackID_Invalid
        effects.frameDuration = CMTime(value: 1, timescale: CMTimeScale(max(1, min(60, options.frameRate))))
        return effects
    }

    private static func exportMP4(
        _ movie: Movie, to url: URL, options: DeliveryOptions, progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        let preset = options.codec == .hevc ? AVAssetExportPresetHEVCHighestQuality : AVAssetExportPresetHighestQuality
        guard let session = AVAssetExportSession(asset: movie.asset, presetName: preset),
            session.supportedFileTypes.contains(.mp4)
        else { throw RenderError.unsupported }
        session.videoComposition = movie.video
        session.audioMix = movie.mix
        session.shouldOptimizeForNetworkUse = true
        let updates = Task {
            for await state in session.states(updateInterval: 0.2) {
                if Task.isCancelled { break }
                if case .exporting(let value) = state { progress(value.fractionCompleted) }
            }
        }
        defer { updates.cancel() }
        try await session.export(to: url, as: .mp4)
    }

    private static func exportGIF(
        _ movie: Movie, to url: URL, progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        let generator = AVAssetImageGenerator(asset: movie.asset)
        generator.videoComposition = movie.video
        generator.requestedTimeToleranceAfter = .zero
        generator.requestedTimeToleranceBefore = .zero
        // Count in media time so floating-point drift cannot request a frame at EOF.
        let duration = try await movie.asset.load(.duration)
        let count = max(1, Int(CMTimeConvertScale(duration, timescale: 10, method: .roundAwayFromZero).value))
        guard let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, count, nil)
        else { throw RenderError.gif }
        CGImageDestinationSetProperties(
            file,
            [
                kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]
            ] as CFDictionary)
        let timing = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.1]] as CFDictionary
        for index in 0..<count {
            try Task.checkCancellation()
            let time = CMTime(value: Int64(index), timescale: 10)
            let frame = try await generator.image(at: time).image
            autoreleasepool { CGImageDestinationAddImage(file, frame, timing) }
            progress(Double(index + 1) / Double(count + 1))
        }
        try Task.checkCancellation()
        guard CGImageDestinationFinalize(file) else { throw RenderError.gif }
    }
}

enum RenderError: LocalizedError {
    case noVideo, unsupported, gifLength, gif, camera, voice

    var errorDescription: String? {
        switch self {
        case .camera: "The camera movie is missing. Restore it or hide the camera."
        case .voice: "A narration clip is missing or invalid. Restore or remove it."
        case .noVideo: "No playable video remains. Check the source movie and your cuts."
        case .unsupported: "This movie cannot be exported in the selected format."
        case .gifLength: "GIFs can be up to 30 seconds. Shorten the edit or export an MP4."
        case .gif: "The GIF could not be written. Check the destination and available space."
        }
    }
}
