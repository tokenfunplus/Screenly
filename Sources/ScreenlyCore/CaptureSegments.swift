import AVFoundation
import Foundation

struct CaptureSegment {
    let movie: URL
    let devices: URL?
    /// Device start minus screen start in host-clock seconds.
    let offset: Double
    let duration: Double
    let clicks: [PointerSample]
    let motion: [PointerSample]
}

/// Joining never re-encodes the original frames. Each pause closes both device streams,
/// and resume begins another segment. Nothing from the paused interval reaches the project.
enum CaptureSegments {
    static func duration(of url: URL) async throws -> Double {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        guard duration.isFinite, duration > 0, try await !asset.loadTracks(withMediaType: .video).isEmpty else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return duration
    }

    static func join(_ clips: [CaptureSegment], microphone: Bool, camera: Bool, to destination: URL) async throws
        -> URL?
    {
        guard let first = clips.first else { throw CaptureIssue.idle }
        guard !FileManager.default.fileExists(atPath: destination.path) else { throw CaptureIssue.occupied }
        if clips.count == 1, !microphone, !camera {
            try FileManager.default.moveItem(at: first.movie, to: destination)
            return nil
        }
        let movie = AVMutableComposition()
        let picture = AVMutableComposition()
        var time = CMTime.zero
        var systemTrack: AVMutableCompositionTrack?
        var micTrack: AVMutableCompositionTrack?
        var videoTrack: AVMutableCompositionTrack?
        var cameraTrack: AVMutableCompositionTrack?

        for clip in clips {
            let screen = AVURLAsset(url: clip.movie)
            let length = try await screen.load(.duration)
            try await append(.video, from: screen, to: movie, track: &videoTrack, at: time, length: length)
            if try await !screen.loadTracks(withMediaType: .audio).isEmpty {
                try await append(.audio, from: screen, to: movie, track: &systemTrack, at: time, length: length)
            }
            if microphone || camera {
                guard let sidecar = clip.devices else { throw CaptureIssue.device }
                let asset = AVURLAsset(url: sidecar)
                if microphone {
                    try await append(
                        .audio, from: asset, to: movie, track: &micTrack,
                        at: time, length: length, offset: clip.offset)
                }
                if camera {
                    try await append(
                        .video, from: asset, to: picture, track: &cameraTrack,
                        at: time, length: length, offset: clip.offset)
                }
            }
            time = time + length
        }
        let folder = first.movie.deletingLastPathComponent()
        let staging = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension("mp4")
        try await write(movie, url: staging, type: .mp4)
        var cameraURL: URL?
        if camera {
            let url = destination.deletingPathExtension().appendingPathExtension("camera.mov")
            guard !FileManager.default.fileExists(atPath: url.path) else { throw CaptureIssue.occupied }
            let temp = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension("mov")
            try await write(picture, url: temp, type: .mov)
            try FileManager.default.moveItem(at: temp, to: url)
            cameraURL = url
        }
        try FileManager.default.moveItem(at: staging, to: destination)
        return cameraURL
    }

    static func alignment(range: CMTimeRange, offset: Double, length: CMTime) throws -> (range: CMTimeRange, at: CMTime)
    {
        let delta = CMTime(seconds: offset, preferredTimescale: 60_000)
        let bounds = CMTimeRange(start: .zero, duration: length)
        let placed = CMTimeRange(start: range.start + delta, duration: range.duration)
        let overlap = CMTimeRangeGetIntersection(bounds, otherRange: placed)
        guard overlap.isValid, !overlap.isEmpty else { throw CaptureIssue.device }
        return (CMTimeRange(start: overlap.start - delta, duration: overlap.duration), overlap.start)
    }

    private static func append(
        _ media: AVMediaType, from asset: AVAsset, to output: AVMutableComposition,
        track: inout AVMutableCompositionTrack?, at start: CMTime, length: CMTime, offset: Double = 0
    ) async throws {
        guard let input = try await asset.loadTracks(withMediaType: media).first else { throw CaptureIssue.device }
        if track == nil {
            track = output.addMutableTrack(withMediaType: media, preferredTrackID: kCMPersistentTrackID_Invalid)
            if media == .video { track?.preferredTransform = try await input.load(.preferredTransform) }
        }
        guard let track else { throw CaptureIssue.device }
        let match = try alignment(range: try await input.load(.timeRange), offset: offset, length: length)
        try track.insertTimeRange(match.range, of: input, at: start + match.at)
    }

    private static func write(_ composition: AVComposition, url: URL, type: AVFileType) async throws {
        guard let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough) else {
            throw CaptureIssue.device
        }
        try await session.export(to: url, as: type)
    }
}
