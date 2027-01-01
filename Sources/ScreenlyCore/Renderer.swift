import AVFoundation
import ImageIO
import UniformTypeIdentifiers

public enum Renderer {
    public static let gifLimit: Double = 30

    private struct Movie {
        let asset: AVMutableComposition
        let video: AVMutableVideoComposition
        let mix: AVAudioMix?
    }

    @MainActor
    public static func playerItem(for edit: Edit) async throws -> AVPlayerItem {
        let movie = try await prepare(edit)
        let player = AVPlayerItem(asset: movie.asset)
        player.videoComposition = movie.video
        player.audioMix = movie.mix
        return player
    }

    /// The destination must be a new file. Incomplete exports are discarded.
    public static func export(
        _ edit: Edit, to url: URL, progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        let ext = url.pathExtension.lowercased()
        guard ext == "gif" || ext == "mp4" else { throw RenderError.unsupported }
        guard ext != "gif" || edit.outputDuration <= gifLimit else { throw RenderError.gifLength }
        guard !FileManager.default.fileExists(atPath: url.path) else { throw CocoaError(.fileWriteFileExists) }
        try Task.checkCancellation()
        let movie = try await prepare(edit, maxDimension: ext == "gif" ? 720 : 3840)
        do {
            if ext == "gif" {
                try await exportGIF(movie, to: url, progress: progress)
            } else {
                try await exportMP4(movie, to: url, progress: progress)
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
    private static func prepare(_ edit: Edit, maxDimension: CGFloat = 3840) async throws -> Movie {
        let source = AVURLAsset(url: edit.source)
        let kept = edit.kept
        guard !kept.isEmpty, let track = try await source.loadTracks(withMediaType: .video).first else {
            throw RenderError.noVideo
        }
        let timeline = AVMutableComposition()
        var cursor = CMTime.zero
        let end = try await source.load(.duration)
        for span in kept {
            try Task.checkCancellation()
            let range = CMTimeRange(
                start: CMTime(seconds: span.start, preferredTimescale: 60_000),
                end: min(end, CMTime(seconds: span.end, preferredTimescale: 60_000))
            )
            guard range.duration > .zero else { continue }
            try await timeline.insertTimeRange(range, of: source, at: cursor)
            cursor = cursor + range.duration
        }
        guard let videoTrack = timeline.tracks(withMediaType: .video).first else { throw RenderError.noVideo }
        videoTrack.preferredTransform = try await track.load(.preferredTransform)
        let audioTracks = timeline.tracks(withMediaType: .audio)
        var mix: AVMutableAudioMix?
        if audioTracks.count > 1 {
            mix = AVMutableAudioMix()
            mix?.inputParameters = audioTracks.map { track in
                let input = AVMutableAudioMixInputParameters(track: track)
                input.setVolume(1 / Float(audioTracks.count).squareRoot(), at: .zero)
                return input
            }
        }
        let scene = RenderScene(edit)
        let effects = try await AVMutableVideoComposition.videoComposition(
            with: timeline,
            applyingCIFiltersWithHandler: { request in
                let frame = scene.frame(
                    request.sourceImage, size: request.renderSize,
                    time: request.compositionTime.seconds)
                request.finish(with: frame, context: nil)
            }
        )
        let size = effects.renderSize
        guard size.width > 0, size.height > 0 else { throw RenderError.noVideo }
        let ratio = min(1, maxDimension / max(size.width, size.height))
        func even(_ edge: CGFloat) -> CGFloat { max(2, (edge * ratio / 2).rounded() * 2) }
        effects.renderSize = CGSize(width: even(size.width), height: even(size.height))
        // A stationary display can have very sparse frames. Effects still need a steady clock.
        effects.sourceTrackIDForFrameTiming = kCMPersistentTrackID_Invalid
        effects.frameDuration = CMTime(value: 1, timescale: 30)
        return Movie(asset: timeline, video: effects, mix: mix)
    }

    private static func exportMP4(
        _ movie: Movie, to url: URL, progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        guard let session = AVAssetExportSession(asset: movie.asset, presetName: AVAssetExportPresetHighestQuality),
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

private enum RenderError: LocalizedError {
    case noVideo, unsupported, gifLength, gif

    var errorDescription: String? {
        switch self {
        case .noVideo: "No playable video remains. Check the source movie and your cuts."
        case .unsupported: "This movie cannot be exported in the selected format."
        case .gifLength: "GIFs can be up to 30 seconds. Shorten the edit or export an MP4."
        case .gif: "The GIF could not be written. Check the destination and available space."
        }
    }
}
