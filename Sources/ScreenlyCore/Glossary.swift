import Foundation

public struct GlossaryTerm: Equatable, Codable, Sendable {
    public let name: String
    public let variants: [String]
    public let pronunciation: String
    public init(name: String, variants: [String], pronunciation: String) {
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.variants = variants.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        self.pronunciation = pronunciation.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Prefer the longest literal match. Replacements are never fed back into the matcher.
struct Glossary {
    private let replacements: [String: String]
    private let matcher: NSRegularExpression?

    init(_ entries: [GlossaryTerm], spoken: Bool = false) {
        var map = [String: String]()
        for entry in entries where !entry.name.isEmpty {
            let replacement = spoken && !entry.pronunciation.isEmpty ? entry.pronunciation : entry.name
            for variant in entry.variants + [entry.name] where !variant.isEmpty {
                map[variant.lowercased()] = replacement
            }
        }
        replacements = map
        let boundary = "[a-zA-Z0-9_]"
        let alternatives = map.keys.sorted { $0.count > $1.count }.map { word in
            let start = word.first?.isASCII == true ? "(?<!\(boundary))" : ""
            let end = word.last?.isASCII == true ? "(?!\(boundary))" : ""
            return start + NSRegularExpression.escapedPattern(for: word) + end
        }
        matcher =
            alternatives.isEmpty
            ? nil
            : try? NSRegularExpression(
                pattern: alternatives.joined(separator: "|"), options: [.caseInsensitive])
    }

    func replacing(_ text: String) -> String {
        guard let matcher else { return text }
        let output = NSMutableString(string: text)
        let matches = matcher.matches(in: text, range: NSRange(location: 0, length: output.length))
        for match in matches.reversed() {
            let original = output.substring(with: match.range)
            if let replacement = replacements[original.lowercased()] {
                output.replaceCharacters(in: match.range, with: replacement)
            }
        }
        return output as String
    }

    func correcting(_ cue: Caption, cuts: [TimeSpan]) -> Caption {
        guard let matcher else { return cue }
        let matches = matcher.matches(in: cue.text, range: NSRange(location: 0, length: cue.text.utf16.count))
        guard !matches.isEmpty else { return cue }
        let overlap = cuts.filter { $0.start < cue.end && $0.end > cue.start }
        guard var words = cue.alignedWords else {
            // Re-estimation can move a previously cut word back into the movie.
            guard overlap.isEmpty else { return cue }
            return Caption(start: cue.start, end: cue.end, text: replacing(cue.text))
        }
        func removed(_ word: TimedWord) -> Bool {
            let mid = (word.start + word.end) / 2
            return overlap.contains { $0.start <= mid && mid < $0.end }
        }
        var offset = 0
        let ends = words.map { word in
            offset += word.text.utf16.count
            return offset
        }
        // The aligned pieces include separators. Process right to left so offsets
        // of earlier matches remain valid even when a phrase becomes one word.
        for match in matches.reversed() {
            let original = (cue.text as NSString).substring(with: match.range)
            guard let replacement = replacements[original.lowercased()], replacement != original else { continue }
            let first = ends.lowerIndex { $0 > match.range.location }
            let last = ends.lowerIndex { $0 >= NSMaxRange(match.range) }
            guard last < words.count else { continue }
            let group = words[first...last]
            let text = group.map(\.text).joined() as NSString
            let start = match.range.location - (first == 0 ? 0 : ends[first - 1])
            let range = NSRange(location: start, length: match.range.length)
            let term = TimedWord(
                start: words[first].start, end: words[last].end,
                text: text.replacingCharacters(in: range, with: replacement))
            guard group.allSatisfy({ removed($0) == removed(term) }) else { continue }
            words.replaceSubrange(first...last, with: [term])
        }
        let updated = words.map(\.text).joined()
        guard updated != cue.text else { return cue }
        return Caption(start: cue.start, end: cue.end, text: updated, words: words)
    }
}

extension Project {
    public func corrected(_ lines: [Caption]) -> [Caption] {
        let dictionary = Glossary(glossary ?? [])
        let cuts = manualRanges
        return lines.map { dictionary.correcting($0, cuts: cuts) }
    }

    public mutating func correctTranscript() {
        // The line count and source times are unchanged. Keep existing cut decisions.
        edit.captions = corrected(edit.captions)
    }
}
