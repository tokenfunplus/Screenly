import Foundation
import NaturalLanguage

/// One source-aligned word or phrase. Times are absolute in the original movie.
public struct TimedWord: Equatable, Codable, Sendable {
    public var start: Double
    public var end: Double
    public var text: String

    public init(start: Double, end: Double, text: String) {
        self.start = start
        self.end = end
        self.text = text
    }

    /// Preserve the transcript exactly, including spaces and punctuation, when
    /// splitting languages that do not consistently use whitespace separators.
    public static func estimate(_ cue: Caption) -> [TimedWord] {
        let text = cue.text
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            cue.end.isFinite, cue.start.isFinite, cue.end > cue.start
        else { return [] }
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        let words = tokenizer.tokens(for: text.startIndex..<text.endIndex)
        let starts = [text.startIndex] + words.dropFirst().map(\.lowerBound) + [text.endIndex]
        let fragments = zip(starts, starts.dropFirst()).map { String(text[$0..<$1]) }
        let weights = fragments.map { max(1, $0.trimmingCharacters(in: .whitespacesAndNewlines).count) }
        let total = Double(weights.reduce(0, +))
        var cursor = cue.start
        return fragments.enumerated().map { index, phrase in
            let end =
                index == fragments.count - 1
                ? cue.end : cursor + Double(weights[index]) / total * (cue.end - cue.start)
            defer { cursor = end }
            return TimedWord(start: cursor, end: end, text: phrase)
        }
    }

    public static func joined(_ words: [TimedWord]) -> String {
        var text = ""
        for word in words {
            if let last = text.last, let first = word.text.first,
                last.isASCII, first.isASCII, last.isLetter || last.isNumber,
                first.isLetter || first.isNumber
            {
                text.append(" ")
            }
            text += word.text
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
