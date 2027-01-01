import Foundation

extension Caption {
    /// Convert model pieces to exact slices of the editable text. If the model
    /// and corrected text disagree, stale pieces must not replace user edits.
    public var alignedWords: [TimedWord]? {
        guard let words, !words.isEmpty else { return nil }
        var cursor = text.startIndex
        var previous = start
        var result = [TimedWord]()
        for word in words {
            let label = word.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !label.isEmpty, word.start >= previous, word.start < word.end, word.end <= end,
                let match = text.range(of: label, range: cursor..<text.endIndex),
                text[cursor..<match.lowerBound].allSatisfy({ $0.isWhitespace || $0.isPunctuation })
            else { return nil }
            var part = word
            let separator = text[cursor..<match.lowerBound]
            if result.isEmpty {
                part.text = String(separator) + label
            } else {
                result[result.count - 1].text += separator
                part.text = label
            }
            result.append(part)
            cursor = match.upperBound
            previous = word.end
        }
        guard text[cursor...].allSatisfy({ $0.isWhitespace || $0.isPunctuation }) else { return nil }
        result[result.count - 1].text += text[cursor...]
        return result
    }

    public var timedWords: [TimedWord] { alignedWords ?? TimedWord.estimate(self) }

    /// Move an edge without letting any stored times escape the new caption.
    public mutating func retime(to span: TimeSpan) {
        guard span.start >= 0, span.duration > 0, span.end.isFinite, end > start else { return }
        let scale = span.duration / (end - start)
        if let words {
            self.words = words.map { word in
                TimedWord(
                    start: max(span.start, span.start + (word.start - start) * scale),
                    end: min(span.end, span.start + (word.end - start) * scale),
                    text: word.text)
            }
        }
        start = span.start
        end = span.end
    }
}

extension Project {
    public var manualRanges: [TimeSpan] {
        (manualCuts ?? []).filter { $0.start >= 0 && $0.end <= edit.duration && $0.end > $0.start }
    }

    public func isRemoved(_ word: TimedWord) -> Bool {
        let midpoint = (word.start + word.end) / 2
        return manualCuts?.contains(where: { $0.start <= midpoint && midpoint < $0.end }) ?? false
    }

    /// Manual edits stay on the source clock even after AI cuts are disabled.
    @discardableResult
    public mutating func removeRange(_ range: TimeSpan) -> Bool {
        guard range.start >= 0, range.end <= edit.duration, range.duration > 0.001 else { return false }
        var merged = [TimeSpan]()
        for span in (manualRanges + [range]).sorted(by: { $0.start < $1.start }) {
            if let last = merged.last, last.end >= span.start {
                merged[merged.count - 1].end = max(last.end, span.end)
            } else {
                merged.append(span)
            }
        }
        var candidate = self
        candidate.manualCuts = merged
        let base = speechForEditing
        var remaining = candidate.speechForEditing
        guard remaining.outputDuration >= min(0.1, base.outputDuration),
            remaining.outputDuration < base.outputDuration - 0.001
        else { return false }
        if let semantic, semantic.enabled {
            remaining.cuts += semantic.spans(in: edit)
            guard remaining.outputDuration >= min(0.25, timeline(pauses: []).outputDuration) else { return false }
        }
        manualCuts = merged
        return true
    }

    public mutating func restoreRange(_ range: TimeSpan) {
        guard range.duration > 0 else { return }
        var restored = [TimeSpan]()
        for span in manualRanges {
            if span.start >= range.end || span.end <= range.start {
                restored.append(span)
            } else {
                if span.start < range.start { restored.append(.init(start: span.start, end: range.start)) }
                if span.end > range.end { restored.append(.init(start: range.end, end: span.end)) }
            }
        }
        manualCuts = restored.isEmpty ? nil : restored
    }

    /// Drop removed words from the projected captions, never from the source transcript.
    func captionsAfterCuts(_ ranges: [TimeSpan]) -> [Caption] {
        guard !ranges.isEmpty else { return edit.captions }
        return edit.captions.map { cue in
            guard ranges.contains(where: { $0.start < cue.end && cue.start < $0.end }) else { return cue }
            let original = cue.timedWords
            let kept = original.filter { !isRemoved($0) }
            guard kept.count < original.count else { return cue }
            var copy = cue
            copy.text = TimedWord.joined(kept)
            copy.words = kept
            return copy
        }
    }

    /// Keep a previous suggestion only when it has an unambiguous match in
    /// both text and time. Cue indexes may change when segmentation changes.
    public mutating func replaceCaptions(_ lines: [Caption]) {
        let old = edit.captions
        edit.captions = lines
        guard var prior = semantic else { return }
        semantic = nil
        let enabled = prior.enabled
        var used = Set<Int>()
        func normalize(_ text: String) -> String {
            text.lowercased().filter { $0.isNumber || $0.isLetter }
        }
        prior.decisions = prior.decisions.compactMap { decision in
            guard old.indices.contains(decision.id) else { return nil }
            let before = old[decision.id]
            let label = normalize(before.text)
            guard !label.isEmpty else { return nil }
            let matches = lines.indices.filter { offset in
                let line = lines[offset]
                let overlap = min(before.end, line.end) - max(before.start, line.start)
                return overlap > 0.5 * max(before.end - before.start, line.end - line.start)
                    && normalize(line.text) == label
            }
            guard matches.count == 1, let id = matches.first, used.insert(id).inserted else { return nil }
            return .init(id: id, reason: decision.reason, remove: decision.remove)
        }
        guard !prior.decisions.isEmpty else { return }
        prior.enabled = true
        let spans = prior.spans(in: edit)
        guard spans.count == prior.decisions.filter(\.remove).count,
            lines.indices.contains(where: { !used.contains($0) })
        else { return }
        prior.enabled = enabled
        semantic = prior
    }

    public mutating func retimeCaption(at index: Int, start: Double, end: Double) {
        let cues = edit.captions
        guard cues.indices.contains(index), start.isFinite, end.isFinite else { return }
        let lower = index == 0 ? 0 : cues[index - 1].end
        let upper = index + 1 == cues.count ? edit.duration : cues[index + 1].start
        let range = TimeSpan(start: max(lower, start), end: min(upper, end))
        guard range.duration >= 0.04 else { return }
        edit.captions[index].retime(to: range)
    }
}

extension Project {
    public mutating func splitCaption(at row: Int, after index: Int) {
        guard edit.captions.indices.contains(row) else { return }
        let cue = edit.captions[row]
        let words = cue.timedWords
        guard words.indices.contains(index), index + 1 < words.count else { return }
        let left = Array(words.prefix(index + 1))
        let right = Array(words.dropFirst(index + 1))
        let boundary = (words[index].end + words[index + 1].start) / 2
        let replacement = [
            Caption(start: cue.start, end: boundary, text: TimedWord.joined(left), words: left),
            Caption(start: boundary, end: cue.end, text: TimedWord.joined(right), words: right),
        ]
        edit.captions.replaceSubrange(row...row, with: replacement)
        if var plan = semantic {
            plan.decisions = plan.decisions.flatMap { item -> [SemanticEdit.Decision] in
                guard item.id >= row else { return [item] }
                let moved = SemanticEdit.Decision(id: item.id + 1, reason: item.reason, remove: item.remove)
                return item.id == row ? [item, moved] : [moved]
            }
            semantic = plan
        }
    }

    /// Correct the selected word without losing timing on the surrounding words.
    public mutating func correctWord(in row: Int, index: Int, text: String) {
        guard edit.captions.indices.contains(row) else { return }
        var words = edit.captions[row].timedWords
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard words.indices.contains(index), !clean.isEmpty else { return }
        let fragment = words[index].text
        let trailing = fragment.reversed().prefix(while: \.isWhitespace).reversed()
        words[index].text = clean + String(trailing)
        edit.captions[row].words = words
        edit.captions[row].text = TimedWord.joined(words)
    }

    /// Keep shared boundaries contiguous when fine-tuning a word's in/out point.
    public mutating func retimeWord(in row: Int, index: Int, start: Double, end: Double) {
        guard edit.captions.indices.contains(row), start.isFinite, end.isFinite else { return }
        let caption = edit.captions[row]
        var words = caption.timedWords
        guard words.indices.contains(index) else { return }
        let first = index == 0
        let last = index == words.count - 1
        let minimum = first ? caption.start : words[index - 1].start + 0.01
        let maximum = last ? caption.end : words[index + 1].end - 0.01
        guard start >= minimum, end <= maximum, end - start >= 0.01 else { return }
        if !first && (words[index - 1].end >= start || words[index - 1].end == words[index].start) {
            words[index - 1].end = start
        }
        if !last && (words[index + 1].start <= end || words[index + 1].start == words[index].end) {
            words[index + 1].start = end
        }
        words[index].start = start
        words[index].end = end
        edit.captions[row].words = words
    }
}

extension Project {
    public mutating func correctMatches(_ search: String, with replacement: String) {
        guard !search.isEmpty, !replacement.isEmpty else { return }
        func replacing(_ text: String) -> String {
            text.replacingOccurrences(of: search, with: replacement, options: .caseInsensitive)
        }
        for i in edit.captions.indices {
            var cue = edit.captions[i]
            let updated = replacing(cue.text)
            guard updated != cue.text else { continue }
            if let words = cue.alignedWords {
                let changed = words.map { TimedWord(start: $0.start, end: $0.end, text: replacing($0.text)) }
                cue.words = TimedWord.joined(changed) == updated ? changed : nil
            } else {
                cue.words = nil
            }
            cue.text = updated
            edit.captions[i] = cue
        }
    }
}

extension Project {
    public func canJoinCaption(at index: Int) -> Bool {
        guard index >= 0, index < edit.captions.count - 1 else { return false }
        if semantic?.decisions.contains(where: { $0.id == index || $0.id == index + 1 }) == true { return false }
        let left = edit.captions[index]
        let right = edit.captions[index + 1]
        guard left.end <= right.start, left.start >= start, right.end <= end else { return false }
        return !manualRanges.contains(where: { $0.start < right.end && $0.end > left.start })
    }

    public mutating func joinCaption(at index: Int) {
        guard canJoinCaption(at: index) else { return }
        let left = edit.captions[index]
        let right = edit.captions[index + 1]
        var words: [TimedWord]?
        if let a = left.alignedWords, let b = right.alignedWords { words = a + b }
        let gap = left.text.last?.isASCII == true && right.text.first?.isASCII == true ? " " : ""
        let joined = Caption(start: left.start, end: right.end, text: left.text + gap + right.text, words: words)
        edit.captions.replaceSubrange(index...index + 1, with: [joined])
        if var plan = semantic {
            plan.decisions = plan.decisions.map { d in
                d.id < index ? d : SemanticEdit.Decision(id: d.id - 1, reason: d.reason, remove: d.remove)
            }
            semantic = plan
        }
    }
}
