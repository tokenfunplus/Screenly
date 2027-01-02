import AVFoundation
import Foundation

enum AudioIssue: LocalizedError {
    case decode, noSpeech, noCaptions

    var errorDescription: String? {
        switch self {
        case .decode: "The audio could not be read. Try another recording."
        case .noSpeech: "No speech was detected. Check the recording's audio and microphone settings."
        case .noCaptions: "Create captions before generating a title, description and chapters."
        }
    }
}

public struct AudioAnalysis: Sendable, Codable {
    public let waveform: [Double]
    public let silences: [TimeSpan]

    /// Estimate volume in short windows, then leave room on both sides of speech.
    /// Fully silent screencasts and videos without audio should stay intact.
    public static func analyze(url: URL, cacheResult: Bool = true) async throws -> AudioAnalysis {
        let cache =
            cacheResult
            ? try? TranscriptCache.directory(for: url).appendingPathComponent("Waveforms")
                .appendingPathComponent(Project.file(for: url).lastPathComponent) : nil
        if let cache, let data = try? Data(contentsOf: cache),
            let prior = try? JSONDecoder().decode(AudioAnalysis.self, from: data)
        {
            return prior
        }
        guard let input = try await AudioReader(url: url) else {
            return AudioAnalysis(waveform: [], silences: [])
        }
        let count = Int(min(1000, ceil(input.duration / AudioReader.windowDuration)))
        var bins = [Double](repeating: 0, count: count)
        var silences: [TimeSpan] = []
        var lastSound = 0.0
        var hasSamples = false
        while let frame = try input.next() {
            hasSamples = true
            let index = min(Int(frame.start / input.duration * Double(count)), count - 1)
            bins[index] = max(bins[index], frame.level)
            if frame.audible {
                if frame.start - lastSound >= 1.1 {
                    silences.append(TimeSpan(start: lastSound == 0 ? 0 : lastSound + 0.2, end: frame.start - 0.2))
                }
                lastSound = frame.end
            }
        }
        if lastSound > 0, input.duration - lastSound >= 1.1 {
            silences.append(TimeSpan(start: lastSound + 0.2, end: input.duration))
        }
        let peak = max(0.001, bins.max() ?? 0)
        let analysis = AudioAnalysis(waveform: hasSamples ? bins.map { sqrt($0 / peak) } : [], silences: silences)
        if let cache, let data = try? JSONEncoder().encode(analysis) {
            try? FileManager.default.createDirectory(
                at: cache.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: cache, options: .atomic)
        }
        return analysis
    }
}

/// Decode and mix all tracks into short mono windows. Keep only the current PCM
/// block in memory, even for a multi-hour recording with several audio tracks.
private final class AudioReader {
    static let sampleRate = 16_000
    static let windowFrames = 640
    static let windowDuration = Double(windowFrames) / Double(sampleRate)

    struct Frame {
        let samples: [Int16]
        let start: Double
        var end: Double { start + Double(samples.count) / Double(sampleRate) }
        let level: Double
        var audible: Bool { level >= 0.007 }  // Approximately -43 dBFS.
    }

    let duration: Double
    private let reader: AVAssetReader
    private let output: AVAssetReaderAudioMixOutput
    private var block: [Int16] = []
    private var blockStart = 0
    private var cursor = 0

    init?(url: URL) async throws {
        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .audio)
        guard !tracks.isEmpty else { return nil }
        duration = try await asset.load(.duration).seconds
        guard duration.isFinite, duration > 0 else { throw AudioIssue.decode }
        reader = try AVAssetReader(asset: asset)
        output = AVAssetReaderAudioMixOutput(
            audioTracks: tracks,
            audioSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: Self.sampleRate,
                AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false,
            ])
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { throw AudioIssue.decode }
        reader.add(output)
        guard reader.startReading() else { throw reader.error ?? AudioIssue.decode }
    }

    deinit { reader.cancelReading() }

    private func readBlock() throws -> Bool {
        guard let buffer = output.copyNextSampleBuffer() else {
            guard reader.status == .completed else { throw reader.error ?? AudioIssue.decode }
            return false
        }
        guard let data = CMSampleBufferGetDataBuffer(buffer) else { throw AudioIssue.decode }
        let timing = CMSampleBufferGetPresentationTimeStamp(buffer)
        guard timing.isNumeric else { throw AudioIssue.decode }
        blockStart = Int(CMTimeConvertScale(timing, timescale: CMTimeScale(Self.sampleRate), method: .default).value)
        let size = CMBlockBufferGetDataLength(data)
        guard size > 0, size.isMultiple(of: 2) else { throw AudioIssue.decode }
        block = [Int16](repeating: 0, count: size / 2)
        let status = block.withUnsafeMutableBytes {
            CMBlockBufferCopyDataBytes(data, atOffset: 0, dataLength: size, destination: $0.baseAddress!)
        }
        guard status == kCMBlockBufferNoErr else { throw AudioIssue.decode }
        return true
    }

    func next() throws -> Frame? {
        try Task.checkCancellation()
        let start = Double(cursor) / Double(Self.sampleRate)
        guard start < duration else { return nil }
        var samples: [Int16] = []
        samples.reserveCapacity(Self.windowFrames)
        while samples.count < Self.windowFrames {
            if cursor >= blockStart + block.count {
                guard try autoreleasepool(invoking: readBlock) else { break }
                continue
            }
            let remaining = Self.windowFrames - samples.count
            if cursor < blockStart {
                // Preserve source time across edits, delayed tracks and packet gaps.
                let gap = min(remaining, blockStart - cursor)
                samples.append(contentsOf: repeatElement(0, count: gap))
                cursor += gap
            } else {
                let offset = cursor - blockStart
                let count = min(remaining, block.count - offset)
                samples.append(contentsOf: block[offset..<(offset + count)])
                cursor += count
            }
        }
        guard !samples.isEmpty else { return nil }
        let energy = samples.reduce(0.0) { $0 + Double($1) * Double($1) }
        return Frame(samples: samples, start: start, level: sqrt(energy / Double(samples.count)) / 32768)
    }
}

enum AudioTranscriber {
    /// The SDK returns plain text. Bound each request by a pause or a short
    /// time window so captions have useful, approximate source timestamps.
    static func captions(
        url: URL, progress: @Sendable (Double) -> Void,
        recognize: @Sendable (Data) async throws -> String
    ) async throws -> [Caption] {
        try await segments(url: url, cache: nil, progress: progress) { data in
            (try await recognize(data), nil)
        }
    }

    static func segments(
        url: URL, cache: TranscriptCache?, progress: @Sendable (Double) -> Void,
        recognize: (Data) async throws -> (String, [TimedWord]?)
    ) async throws -> [Caption] {
        guard let input = try await AudioReader(url: url) else { throw AudioIssue.noSpeech }
        var result: [Caption] = []
        var frames: [AudioReader.Frame] = []
        var lastVoice = 0
        progress(0)
        while true {
            let frame = try input.next()
            if let frame {
                frames.append(frame)
                if frame.audible { lastVoice = frames.count }
                if lastVoice == 0 {
                    if frames.count > 3 { frames.removeFirst() }
                    continue
                }
                let quiet = frames.count - lastVoice
                if frames.count < 150, quiet < (frames.count >= 100 ? 3 : 9) { continue }
            }
            guard lastVoice > 0 else { break }

            // At six seconds of continuous sound, prefer the quietest frame
            // in the final second. Carry subsequent samples into the next call.
            var end = min(lastVoice + 3, frames.count)
            var consumed = frames.count
            if frames.count >= 150, lastVoice == frames.count,
                let low = (125..<150).min(by: { frames[$0].level < frames[$1].level })
            {
                end = low + 1
                consumed = end
            }
            let start = frames[0].start
            let stop = min(input.duration, frames[end - 1].end)
            let cue: Caption
            if let prior = cache?.load(start: start, end: stop) {
                cue = prior
            } else {
                let data = waveFile(samples: frames.prefix(end).flatMap(\.samples))
                try Task.checkCancellation()
                let (text, pieces) = try await recognize(data)
                try Task.checkCancellation()
                let words = pieces?.compactMap { piece -> TimedWord? in
                    let a = start + piece.start
                    let b = min(stop, start + piece.end)
                    return b > a ? TimedWord(start: a, end: b, text: piece.text) : nil
                }
                cue = Caption(
                    start: start, end: stop, text: text.trimmingCharacters(in: .whitespacesAndNewlines), words: words)
                cache?.save(cue)
            }
            if !cue.text.isEmpty { result.append(cue) }
            progress(min(1, stop / input.duration))
            frames.removeFirst(consumed)
            lastVoice = max(0, lastVoice - consumed)
            if frame == nil { break }
        }
        guard !result.isEmpty else { throw AudioIssue.noSpeech }
        progress(1)
        return result
    }

    /// Serialize one short 16 kHz PCM clip in memory. No intermediate files.
    static func waveFile(samples: [Int16]) -> Data {
        let size = UInt32(samples.count * 2)
        let rate = UInt32(AudioReader.sampleRate)
        var data = Data()
        func put<T: FixedWidthInteger>(_ field: T) {
            withUnsafeBytes(of: field.littleEndian) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: "RIFF".utf8)
        put(size + 36)
        data.append(contentsOf: "WAVEfmt ".utf8)
        put(UInt32(16))
        put(UInt16(1))
        put(UInt16(1))
        put(rate)
        put(rate * 2)
        put(UInt16(2))
        put(UInt16(16))
        data.append(contentsOf: "data".utf8)
        put(size)
        samples.withUnsafeBytes { data.append(contentsOf: $0) }
        return data
    }
}
