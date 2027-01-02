import CryptoKit
import Foundation

/// Keep editing decisions separate from the movie. Project files never contain grants or model IDs.
public struct Project: Equatable, Codable, Sendable {
    public var edit: Edit
    public var start: Double
    public var end: Double
    public var removePauses = false
    public var notes = ""
    public var publicationDrafts: [String: String]?
    public var semantic: SemanticEdit?
    public var manualCuts: [TimeSpan]?
    public var splits: [Double]?
    public var glossary: [GlossaryTerm]?
    public var guide: StepGuide?
    public var activeLanguage: String?
    public var languages: [String: TutorialLanguage]?

    public init(edit: Edit) {
        self.edit = edit
        self.start = 0
        self.end = edit.duration
    }

    public func timeline(pauses: [TimeSpan]) -> Edit {
        var result = edit
        var trims: [TimeSpan] = []
        if start > 0 { trims.append(TimeSpan(start: 0, end: start)) }
        if end < edit.duration { trims.append(TimeSpan(start: end, end: edit.duration)) }
        trims += manualRanges
        result.cuts = trims
        result.captions = captionsAfterCuts(manualRanges)
        if removePauses {
            result.cuts += pauses
            // Never allow the detector to remove an entire quiet recording.
            if result.outputDuration < min(end - start, 0.25) { result.cuts = trims }
        }
        guard let semantic, semantic.enabled else { return result }
        let spans = semantic.spans(in: edit)
        guard !spans.isEmpty else { return result }
        let base = result
        result.cuts += spans
        // Avoid flashes of removed takes between speech cuts and silence cuts.
        if removePauses {
            for fragment in result.kept where fragment.duration < 0.2 {
                if spans.contains(where: { $0.start == fragment.end || $0.end == fragment.start }),
                    !edit.captions.contains(where: { $0.start < fragment.end && $0.end > fragment.start })
                {
                    result.cuts.append(fragment)
                }
            }
        }
        return result.outputDuration >= min(base.outputDuration, 0.25) ? result : base
    }

    public var speechForEditing: Edit {
        var copy = self
        copy.semantic = nil
        return copy.timeline(pauses: [])
    }

    /// Count the transcript cuts first, then attribute any additional gap cleanup to pauses.
    public var speechCutDuration: Double {
        max(0, speechForEditing.outputDuration - timeline(pauses: []).outputDuration)
    }

    public mutating func apply(_ proposal: SemanticEdit) throws {
        var candidate = self
        candidate.semantic = proposal
        let retained = candidate.timeline(pauses: [])
        let available = speechForEditing.outputDuration
        guard retained.outputDuration >= min(0.25, available),
            retained.captions.contains(where: {
                !$0.text.isEmpty && retained.outputTime(at: $0.end) > retained.outputTime(at: $0.start)
            }),
            proposal.spans(in: edit).count == proposal.decisions.count,
            proposal.decisions.isEmpty || retained.outputDuration < available - 0.001
        else { throw SemanticIssue.unsafe }
        semantic = proposal
    }

    public static func load(from file: URL, movie: URL, duration: Double) throws -> Project {
        var project = try JSONDecoder().decode(Project.self, from: Data(contentsOf: file))
        guard abs(project.edit.duration - duration) < 0.01,
            project.start >= 0, project.start < project.end, project.end <= duration + 0.01,
            (1...2.3).contains(project.edit.style.zoom), (0...0.18).contains(project.edit.style.inset)
        else { throw CocoaError(.fileReadCorruptFile) }
        project.edit.duration = duration
        project.end = min(duration, project.end)
        guard project.guide?.isValid(duration: duration) ?? true, project.validLanguages,
            project.manualRanges.count == (project.manualCuts?.count ?? 0),
            project.splits?.allSatisfy({ $0 > 0 && $0 < duration }) ?? true,
            project.speechForEditing.outputDuration > 0
        else { throw CocoaError(.fileReadCorruptFile) }
        if let decisions = project.semantic?.decisions,
            decisions.contains(where: { !project.edit.captions.indices.contains($0.id) })
                || Set(decisions.map(\.id)).count != decisions.count
        {
            project.semantic = nil
        }
        // Only open the movie chosen by the user.
        project.edit.source = movie
        return project
    }

    public func save(to file: URL) throws {
        let data = try JSONEncoder().encode(self)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
    }

    public static func file(for url: URL) throws -> URL {
        // A reused URL may still hold attributes for a previous revision.
        var current = url
        current.removeAllCachedResourceValues()
        let info = try current.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
        let signature =
            "\(url.standardizedFileURL.path)|\(info.fileSize ?? 0)|\(info.contentModificationDate?.timeIntervalSince1970 ?? 0)"
        let key = SHA256.hash(data: Data(signature.utf8)).map { String(format: "%02x", $0) }.joined()
        return try ProjectStore.folder().appending(path: "\(key).json")
    }
}

extension Edit {
    /// Subtitle files use the same timeline as the rendered picture.
    public var subtitles: String {
        var lines: [String] = []
        func stamp(_ seconds: Double) -> String {
            let ms = Int((seconds * 1000).rounded())
            return String(format: "%02d:%02d:%02d,%03d", ms / 3_600_000, ms / 60000 % 60, ms / 1000 % 60, ms % 1000)
        }
        for cue in captions {
            let start = outputTime(at: cue.start)
            let end = outputTime(at: cue.end)
            let text = cue.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard end - start > 0.001, !text.isEmpty else { continue }
            lines.append("\(lines.count + 1)\n\(stamp(start)) --> \(stamp(end))\n\(text)\n")
        }
        return lines.joined(separator: "\n")
    }
}
