import Foundation

/// Seconds in the source movie. Pointer coordinates use the top left as the origin.
public struct PointerSample: Codable, Equatable, Sendable {
    public let time: Double
    public let x: Double
    public let y: Double

    public init(time: Double, x: Double, y: Double) {
        self.time = time
        self.x = x
        self.y = y
    }
}

public struct TimeSpan: Codable, Equatable, Sendable {
    public var start: Double
    public var end: Double
    public var duration: Double { end - start }

    public init(start: Double, end: Double) {
        self.start = start
        self.end = end
    }
}

public struct Caption: Codable, Equatable, Sendable {
    public var start: Double
    public var end: Double
    public var text: String
    public var words: [TimedWord]?

    public init(start: Double, end: Double, text: String, words: [TimedWord]? = nil) {
        self.start = start
        self.end = end
        self.text = text
        self.words = words
    }
}

public enum Backdrop: String, Codable, CaseIterable, Sendable {
    case lagoon, iris, sunset, graphite, none

    public var colors: [UInt32] {
        switch self {
        case .lagoon: [0x124486, 0x1489A8, 0x78E3C2]
        case .iris: [0x3C38AC, 0x8A78F5, 0xF1B7E9]
        case .sunset: [0x9A345D, 0xF57962, 0xFFCD88]
        case .graphite: [0x111419, 0x272B36, 0x596573]
        case .none: [0x000000, 0x000000, 0x000000]
        }
    }
}

public struct VideoStyle: Codable, Equatable, Sendable {
    public var backdrop: Backdrop = .iris
    public var inset: Double = 0.085
    public var zoom: Double = 1.55
    public var showClicks = true
    public var showHalo = true
    public var cursor: CursorStyle?
    public var openingTitle: String?
    public var closingTitle: String?
    public var showCaptions = true
    public var aspect: CanvasAspect?
    public var detailPanel: Bool?
    public var preset: CameraPreset?
    public var curve: CameraCurve?
    public var cameraSpeed: Double?
    public var pointerScale: Double?
    public var pointerColor: PointerColor?
    public var captionScale: Double?
    public var captionFace: CaptionFace?
    public var captionPlate: Double?
    public var captionOutline: Bool?
    public var animateCaptions: Bool?
    public var showShortcuts: Bool?
    public var cornerRadius: Double?
    public var shadowStrength: Double?
    public var border: Double?
    public var wallpaper: URL?
    public var watermark: URL?
    public var brand: String?
    public var showCamera: Bool?
    public var cameraSize: Double?
    public var cameraCorner: CameraCorner?
    public var cameraCircle: Bool?
    public var cameraEffect: CameraEffect?

    public init() {}
}

public struct Edit: Codable, Equatable, Sendable {
    public var source: URL
    public var duration: Double { didSet { clock = PlaybackIndex() } }
    public var clicks: [PointerSample]
    public var motion: [PointerSample]
    public var captions: [Caption]
    public var cuts: [TimeSpan] { didSet { clock = PlaybackIndex() } }
    public var style: VideoStyle
    public var masks: [PrivacyMask]?
    public var voiceovers: [Voiceover]?
    public var keyframes: [ZoomKeyframe]?
    public var capture: CaptureMetadata?
    public var audio: SoundSettings?
    public var speeds: [SpeedRange]? { didSet { clock = PlaybackIndex() } }
    private var clock = PlaybackIndex()

    private enum CodingKeys: String, CodingKey {
        case source, duration, clicks, motion, captions, cuts, style, masks, voiceovers, keyframes, capture, audio,
            speeds
    }

    public init(
        source: URL, duration: Double, clicks: [PointerSample] = [], motion: [PointerSample] = [],
        captions: [Caption] = [],
        cuts: [TimeSpan] = [], style: VideoStyle = VideoStyle()
    ) {
        self.source = source
        self.duration = duration
        self.clicks = clicks
        self.motion = motion
        self.captions = captions
        self.cuts = cuts
        self.style = style
    }

    /// Clip, sort and merge removals before mapping between the original and the preview.
    public var kept: [TimeSpan] {
        var spans: [TimeSpan] = []
        var cursor = 0.0
        for cut in cuts.sorted(by: { $0.start < $1.start }) where cut.end > cut.start {
            let lower = min(duration, max(0, cut.start))
            if lower > cursor { spans.append(TimeSpan(start: cursor, end: lower)) }
            cursor = min(duration, max(cursor, cut.end))
        }
        if cursor < duration { spans.append(TimeSpan(start: cursor, end: duration)) }
        return spans
    }

    var playbackRanges: [PlaybackRange] {
        clock.load(build: buildPlaybackRanges)
    }

    private func buildPlaybackRanges() -> [PlaybackRange] {
        var ranges: [PlaybackRange] = []
        var elapsed = 0.0
        func add(_ start: Double, _ end: Double, rate: Double = 1) {
            guard end > start else { return }
            let range = PlaybackRange(span: TimeSpan(start: start, end: end), outputStart: elapsed, rate: rate)
            ranges.append(range)
            elapsed = range.outputEnd
        }
        let speeds = (speeds ?? []).filter {
            $0.rate.isFinite && $0.rate != 1 && $0.end > $0.start
        }.sorted { $0.start < $1.start }
        var i = 0
        for span in kept {
            var cursor = span.start
            while i < speeds.count, speeds[i].start < span.end {
                let change = speeds[i]
                if change.end <= cursor {
                    i += 1
                    continue
                }
                add(cursor, change.start)
                add(max(change.start, cursor), min(span.end, change.end), rate: max(0.25, min(8, change.rate)))
                cursor = min(span.end, change.end)
                if change.end > span.end { break }
                i += 1
            }
            add(cursor, span.end)
        }
        return ranges
    }

    public var outputDuration: Double { playbackRanges.last?.outputEnd ?? 0 }

    public func sourceTime(at outputTime: Double) -> Double {
        let ranges = playbackRanges
        let index = ranges.lowerIndex { outputTime < $0.outputEnd }
        if index < ranges.count {
            let range = ranges[index]
            return range.span.start + max(0, outputTime - range.outputStart) * range.rate
        }
        return ranges.last?.span.end ?? 0
    }

    public func outputTime(at sourceTime: Double) -> Double {
        let ranges = playbackRanges
        let index = ranges.lowerIndex { sourceTime < $0.span.end }
        if index < ranges.count { return ranges[index].output(at: sourceTime) }
        return ranges.last?.outputEnd ?? 0
    }
}

public struct SpeedRange: Codable, Equatable, Sendable {
    public var start: Double
    public var end: Double
    public var rate: Double
    public init(start: Double, end: Double, rate: Double) {
        self.start = start
        self.end = end
        self.rate = rate
    }
}

struct PlaybackRange: Sendable {
    let span: TimeSpan
    let outputStart: Double
    let rate: Double
    var outputEnd: Double { outputStart + span.duration / rate }

    func output(at source: Double) -> Double {
        outputStart + min(span.duration, max(0, source - span.start)) / rate
    }
}

/// Edit snapshots share only the time index. A change to any time input creates a new index.
/// The cache has no effect on equality or the on-disk project representation.
private final class PlaybackIndex: @unchecked Sendable, Equatable {
    static func == (_ lhs: PlaybackIndex, _ rhs: PlaybackIndex) -> Bool { true }

    private let lock = NSLock()
    private var memoized: [PlaybackRange]?

    func load(build: () -> [PlaybackRange]) -> [PlaybackRange] {
        lock.withLock {
            if let memoized { return memoized }
            let ranges = build()
            memoized = ranges
            return ranges
        }
    }
}

extension Array {
    func lowerIndex(matching predicate: (Element) -> Bool) -> Int {
        var lo = 0
        var hi = count
        while lo < hi {
            let mid = lo + (hi - lo) / 2
            if predicate(self[mid]) { hi = mid } else { lo = mid + 1 }
        }
        return lo
    }
}
