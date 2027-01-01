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

    public init(start: Double, end: Double, text: String) {
        self.start = start
        self.end = end
        self.text = text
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
    public var showCaptions = true

    public init() {}
}

public struct Edit: Codable, Equatable, Sendable {
    public var source: URL
    public var duration: Double
    public var clicks: [PointerSample]
    public var motion: [PointerSample]
    public var captions: [Caption]
    public var cuts: [TimeSpan]
    public var style: VideoStyle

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

    public var outputDuration: Double { kept.reduce(0) { $0 + $1.duration } }

    public func sourceTime(at outputTime: Double) -> Double {
        var remaining = max(0, outputTime)
        let ranges = kept
        for range in ranges {
            if remaining < range.duration { return range.start + remaining }
            remaining -= range.duration
        }
        return ranges.last?.end ?? 0
    }

    public func outputTime(at sourceTime: Double) -> Double {
        var time = 0.0
        for range in kept {
            if sourceTime <= range.start { break }
            time += min(sourceTime, range.end) - range.start
        }
        return time
    }
}
