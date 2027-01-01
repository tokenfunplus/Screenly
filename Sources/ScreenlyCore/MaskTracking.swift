import Foundation

extension PrivacyMask {
    public struct Position: Codable, Equatable, Sendable {
        public let time: Double
        public let rect: CGRect
    }

    /// Re-scanning after a cut may split a single moving region into several tracks.
    /// Compare geometry across the retained interval, regardless of path identity.
    func covers(_ candidate: PrivacyMask) -> Bool {
        if path == nil {
            return box.contains(candidate.box) && (candidate.path ?? []).allSatisfy { box.contains($0.rect) }
        }
        if path == candidate.path && box == candidate.box { return true }
        // The swept rectangles are constant between position timestamps. Check
        // both paths at every change, even when a trim leaves just one frame.
        func containsRegion(at time: Double) -> Bool {
            let required = candidate.area(at: time)
            // Allow for sub-frame OCR jitter inside the scan's extra detection padding.
            let core = required.insetBy(dx: min(0.006, required.width * 0.1), dy: min(0.007, required.height * 0.1))
            return area(at: time).contains(core)
        }
        guard containsRegion(at: candidate.start) else { return false }
        for samples in [path, candidate.path] {
            guard let samples else { continue }
            let first = samples.lowerIndex { $0.time > candidate.start }
            for point in samples[first...] {
                if point.time >= candidate.end { break }
                guard containsRegion(at: point.time) else { return false }
            }
        }
        return true
    }

    var box: CGRect { CGRect(x: x, y: y, width: width, height: height) }

    /// Cover both ends of a sampled movement. Linear interpolation alone can expose
    /// the text during a scroll that accelerates or stops between observations.
    public func area(at time: Double) -> CGRect {
        guard let path, let first = path.first else { return box }
        let i = path.lowerIndex { $0.time > time }
        if i == 0 { return first.rect }
        let previous = path[i - 1]
        guard i < path.count else { return previous.rect }
        return previous.rect.union(path[i].rect)
    }
}

/// Matching labels are held in memory for this scan only. Project files retain geometry.
struct MaskTracker {
    private struct Track {
        let label: String?
        var region: PrivacyMask
        var last: PrivacyMask.Position
    }

    private var tracks = [Track]()
    let interval: Double
    let span: TimeSpan

    init(interval: Double, span: TimeSpan) {
        self.interval = interval
        self.span = span
    }

    mutating func observe(_ detections: [(CGRect, String?)], at time: Double, terms: [String]) {
        for (rect, text) in detections {
            if let text, !FrameReview.sensitive(text, terms: terms) { continue }
            var mask = FrameReview.mask(
                rect: rect, seconds: time, interval: interval, duration: span.end,
                effect: text == nil ? .solid : .gaussian)
            mask.start = max(mask.start, span.start)
            let key = text?.lowercased().filter { $0.isLetter || $0.isNumber }
            let sample = PrivacyMask.Position(time: time, rect: mask.box)
            var closest: Int?
            var limit = text == nil ? 0.18 : 0.46
            for index in tracks.indices.suffix(100).reversed() {
                let track = tracks[index]
                let gap = time - track.last.time
                guard gap > 0, gap <= interval * 2.1, track.label == key else { continue }
                let a = track.last.rect
                let d = hypot(a.midX - mask.box.midX, a.midY - mask.box.midY)
                if d < limit {
                    limit = d
                    closest = index
                }
            }
            guard let i = closest else {
                tracks.append(Track(label: key, region: mask, last: sample))
                continue
            }
            let last = tracks[i].last
            tracks[i].region.end = mask.end
            if mask.box != last.rect {
                if tracks[i].region.path == nil {
                    tracks[i].region.path = [last]
                } else if tracks[i].region.path?.last?.time != last.time {
                    tracks[i].region.path?.append(last)
                }
                tracks[i].region.path?.append(sample)
            }
            tracks[i].last = sample
        }
    }

    var results: [PrivacyMask] { tracks.map(\.region) }
}
