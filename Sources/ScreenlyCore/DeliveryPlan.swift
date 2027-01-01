import Foundation

extension Edit {
    /// Keep source timestamps intact when extracting a window of edited playback.
    public func excerpt(from start: Double, to end: Double) -> Edit {
        var result = self
        if start > 0 { result.cuts.append(.init(start: 0, end: sourceTime(at: start))) }
        if end < outputDuration { result.cuts.append(.init(start: sourceTime(at: end), end: duration)) }
        // Do not carry words from outside the excerpt into either the picture or its SRT.
        let retained = result.kept
        guard let first = retained.first, let last = retained.last else {
            result.captions = []
            return result
        }
        result.captions = captions.compactMap { cue in
            let lower = max(cue.start, first.start)
            let upper = min(cue.end, last.end)
            guard lower < upper else { return nil }
            guard lower > cue.start || upper < cue.end else { return cue }
            let words = cue.timedWords.compactMap { word -> TimedWord? in
                let mid = (word.start + word.end) / 2
                let index = retained.lowerIndex { $0.end > mid }
                guard index < retained.count, retained[index].start <= mid else { return nil }
                return TimedWord(start: max(lower, word.start), end: min(upper, word.end), text: word.text)
            }
            guard !words.isEmpty else { return nil }
            return Caption(
                start: lower, end: upper, text: TimedWord.joined(words), words: cue.alignedWords == nil ? nil : words)
        }
        return result
    }
}

public struct CutComparison: Sendable {
    public let before: Edit
    public let after: Edit

    public init?(project: Project, pauses: [TimeSpan], line: Int) {
        guard let index = project.semantic?.decisions.firstIndex(where: { $0.id == line }),
            project.edit.captions.indices.contains(line)
        else { return nil }
        var copy = project
        copy.semantic?.enabled = true
        copy.semantic?.decisions[index].remove = false
        let full = copy.timeline(pauses: pauses)
        copy.semantic?.decisions[index].remove = true
        let trimmed = copy.timeline(pauses: pauses)
        let cue = project.edit.captions[line]
        guard full.outputDuration - trimmed.outputDuration > 0.001 else { return nil }
        let head = full.outputTime(at: cue.start)
        let tail = full.outputTime(at: cue.end)
        var leading = max(0, head - 2)
        var trailing = min(full.outputDuration, tail + 2)
        // Allow the listener to hear adjacent short sentences through their natural boundaries.
        for index in full.spokenLines {
            let adjacent = full.captions[index]
            let start = full.outputTime(at: adjacent.start)
            let end = full.outputTime(at: adjacent.end)
            if start < leading && end > leading && head - start <= 4.5 { leading = max(0, start - 0.1) }
            if start < trailing && end > trailing && end - tail <= 4.5 {
                trailing = min(full.outputDuration, end + 0.1)
            }
        }
        let first = full.sourceTime(at: leading)
        let last = full.sourceTime(at: trailing)
        before = full.excerpt(from: full.outputTime(at: first), to: full.outputTime(at: last))
        after = trimmed.excerpt(from: trimmed.outputTime(at: first), to: trimmed.outputTime(at: last))
        guard after.outputDuration > 0.05 else { return nil }
    }
}

public enum DeliveryPlatform: String, CaseIterable, Sendable {
    case youtube = "YouTube"
    case shorts = "YouTube Shorts"
    case red = "Xiaohongshu"

    public var aspect: CanvasAspect {
        switch self {
        case .youtube: .landscape
        case .shorts: .portrait
        case .red: .vertical
        }
    }

    public func version(of edit: Edit) -> Edit {
        var output = edit
        output.style.aspect = aspect
        if self != .youtube {
            output.style.animateCaptions = true
            output.style.detailPanel = true
            output.style.inset = min(0.055, edit.style.inset)
            output.style.captionScale = min(1.1, edit.style.captionScale ?? 1)
        }
        guard self == .shorts, edit.outputDuration > 60 else { return output }
        let actions = edit.clicks.map(\.time) + (edit.capture?.markers ?? [])
        let events = actions.filter { time in
            edit.outputTime(at: time + 0.001) > edit.outputTime(at: time)
        }.map { edit.outputTime(at: $0) }.sorted()
        var start = 0.0
        var best = 0
        var end = 0
        for (i, event) in events.enumerated() {
            let candidate = max(0, min(event - 3, edit.outputDuration - 60))
            while end < events.count && events[end] < candidate + 60 { end += 1 }
            if end - i > best {
                start = candidate
                best = end - i
            }
        }
        // Prefer speech boundaries so a short does not end in the middle of a sentence.
        let lines = edit.spokenLines.map { edit.captions[$0] }
        if let cue = lines.last(where: {
            edit.outputTime(at: $0.start) <= start && edit.outputTime(at: $0.start) >= start - 2
        }) {
            start = edit.outputTime(at: cue.start)
        }
        let finish =
            lines.map { edit.outputTime(at: $0.end) }.last(where: { $0 <= start + 60 && $0 >= start + 56 }) ?? start
            + 60
        return output.excerpt(from: start, to: finish)
    }
}
