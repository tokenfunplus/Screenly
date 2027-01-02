import AVFoundation
import Foundation

public struct QualityFlag: Sendable, Identifiable {
    public let id = UUID()
    public let reason: String
    public let sourceTime: Double
    public init(_ reason: String, _ time: Double) {
        self.reason = reason
        sourceTime = time
    }
}

public enum QualityScan {
    public static func inspect(edit: Edit, progress: @Sendable (Double) -> Void) async throws -> [QualityFlag] {
        var result = layoutFlags(edit)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("mix.m4a")
        if try await PrivacyReview.exportMix(edit, to: file) {
            let audio = try await AudioAnalysis.analyze(url: file, cacheResult: false)
            if audio.waveform.max() ?? 0 == 0 {
                result.append(.init("Silent soundtrack", edit.sourceTime(at: 0)))
            } else {
                for s in audio.silences where s.duration > 4 {
                    result.append(.init("Long silence", edit.sourceTime(at: s.start)))
                }
                let length = try await AVURLAsset(url: file).load(.duration).seconds
                if edit.outputDuration - length > 4 {
                    result.append(.init("Long silence", edit.sourceTime(at: length)))
                }
            }
        } else {
            result.append(.init("No audio track", edit.sourceTime(at: 0)))
        }
        progress(0.25)
        let movie = try await Renderer.prepare(edit, options: .init(longEdge: 640))
        let frames = AVAssetImageGenerator(asset: movie.asset)
        frames.videoComposition = movie.video
        frames.requestedTimeToleranceAfter = .zero
        frames.requestedTimeToleranceBefore = .zero
        let count = max(1, Int(min(400, ceil(edit.outputDuration * 2))))
        var black = false
        let source = FrameReview(url: edit.source, edge: 320)
        for i in 0..<count {
            try Task.checkCancellation()
            let t = (Double(i) + 0.5) / Double(count) * edit.outputDuration
            let seconds = edit.sourceTime(at: t)
            let picture = try await frames.image(at: CMTime(seconds: t, preferredTimescale: 600)).image
            let raw = try await source.frame(seconds)
            let dark = [picture, raw].contains { image in
                let values = FrameReview.pixels(image)
                return values.filter { $0 < 12 }.count * 100 > values.count * 98
            }
            if dark && !black { result.append(.init("Possible black frame", seconds)) }
            black = dark
            progress(0.25 + 0.75 * Double(i + 1) / Double(count))
        }
        return result.sorted { $0.sourceTime < $1.sourceTime }
    }

    static func layoutFlags(_ edit: Edit) -> [QualityFlag] {
        var flags = [QualityFlag]()
        guard edit.style.showCaptions else { return [] }
        var end = 0.0
        let tall = (edit.style.aspect?.ratio ?? 1) < 1
        for cue in edit.narrationCues() {
            let length = edit.outputTime(at: cue.end) - edit.outputTime(at: cue.start)
            let chars = Double(cue.text.reduce(0) { $0 + ($1.isASCII ? 1 : 2) })
            if cue.start < end { flags.append(.init("Overlapping subtitles", cue.start)) }
            end = max(cue.end, end)
            if chars * (edit.style.captionScale ?? 1) > (tall ? 72 : 146) || chars > length * 26 {
                flags.append(.init("Subtitle may be hard to read", cue.start))
            }
            if let pointer =
                (edit.clicks.first {
                    $0.time >= cue.start && $0.time < cue.end && $0.y > 0.80 && (0.08...0.92).contains($0.x)
                })
            {
                flags.append(.init("Check cursor and subtitle overlap", pointer.time))
            }
        }
        return flags
    }
}

extension FrameReview {
    /// Treat minor progress indicators as background activity. Never fast-forward a
    /// spoken, annotated, previously timed or deliberately marked interval.
    public func waits(in edit: Edit, audio: AudioAnalysis?, progress: @Sendable (Double) -> Void) async throws
        -> [TimeSpan]
    {
        let waveform = audio?.waveform ?? []
        let quiet = waveform.max() ?? 0 == 0
        let voice = edit.voiceovers ?? []
        var moments = edit.clicks.map(\.time) + (edit.capture?.markers ?? [])
        moments += (edit.capture?.interactions ?? []).map(\.time)
        moments += (edit.capture?.shortcuts ?? []).map(\.start)
        let fixed = moments.sorted()
        let spans = edit.kept
        var waits = [TimeSpan]()
        var elapsed = 0.0
        let total = spans.reduce(0) { $0 + $1.duration }
        for range in spans {
            var previous = [UInt8]()
            var began = range.start
            func flush(_ end: Double) {
                if end - began >= 4 { waits.append(.init(start: began + 0.5, end: end - 0.5)) }
            }
            var t = range.start
            while t < range.end {
                try Task.checkCancellation()
                let stop = min(t + 0.75, range.end)
                let action = fixed.lowerIndex { $0 >= t }
                let speech = !quiet && !(audio?.silences.contains { $0.start <= t && $0.end >= stop } ?? false)
                let protect =
                    speech || (action < fixed.count && fixed[action] < stop)
                    || edit.captions.contains { $0.start < stop && $0.end > t }
                    || voice.contains { $0.start < stop && $0.end > t }
                    || (edit.speeds ?? []).contains { $0.start < stop && $0.end > t }
                    || (edit.capture?.drawings ?? []).contains { $0.start < stop && $0.end > t }
                if protect {
                    flush(t)
                    began = stop
                    previous = []
                } else {
                    let pixels = Self.pixels(try await frame((t + stop) / 2))
                    if !previous.isEmpty && zip(pixels, previous).filter({ abs(Int($0) - Int($1)) > 22 }).count > 32 {
                        flush(t)
                        began = t
                    }
                    previous = pixels
                }
                t = stop
                progress(min(1, (elapsed + t - range.start) / max(total, 0.001)))
            }
            flush(range.end)
            elapsed += range.duration
        }
        return waits
    }
}
