import AVFoundation
import Foundation

/// Keep language-specific decisions outside the shared source, masks and visual style.
public struct TutorialLanguage: Codable, Equatable, Sendable {
    public var captions: [Caption]
    public var voiceovers: [Voiceover]?
    public var guide: StepGuide?
    public var semantic: SemanticEdit?
    public var notes: String
    public var speeds: [SpeedRange]?
    public var publicationDrafts: [String: String]?
    public init(_ project: Project) {
        captions = project.edit.captions
        voiceovers = project.edit.voiceovers
        guide = project.guide
        notes = project.notes
        semantic = project.semantic
        speeds = project.edit.speeds
        publicationDrafts = project.publicationDrafts
    }
}

extension Project {
    public static let tutorialLocales = ["en", "zh-Hans", "ja"]
    public var languageKey: String { activeLanguage ?? guide?.language ?? "original" }
    public var availableLanguages: [String] {
        (["original"] + Self.tutorialLocales).filter { $0 == languageKey || languages?[$0] != nil }
    }
    var validLanguages: Bool {
        let codes = Set(Self.tutorialLocales + ["original"])
        return codes.contains(languageKey)
            && (languages ?? [:]).allSatisfy { code, variant in
                codes.contains(code) && (variant.guide?.isValid(duration: edit.duration) ?? true)
                    && (variant.semantic?.decisions ?? []).allSatisfy { variant.captions.indices.contains($0.id) }
                    && (variant.voiceovers ?? []).allSatisfy {
                        $0.url.isFileURL && $0.start >= 0 && $0.start < $0.end && $0.end <= edit.duration + 0.01
                    }
            }
    }
    public mutating func saveLanguage() {
        let key = languageKey
        let copy = TutorialLanguage(self)
        if languages == nil { languages = [:] }
        languages?[key] = copy
    }
    public mutating func activateLanguage(_ language: String) {
        guard language != languageKey, let track = languages?[language] else { return }
        saveLanguage()
        languages?.removeValue(forKey: language)
        activeLanguage = language
        edit.captions = track.captions
        edit.voiceovers = track.voiceovers
        edit.speeds = track.speeds
        semantic = track.semantic
        notes = track.notes
        guide = track.guide
        publicationDrafts = track.publicationDrafts
    }

    /// Rebuilding subtitles must not bring discarded takes back. Lock the visible cut map
    /// first because the old semantic decisions refer to the old subtitle indices.
    public mutating func useStepScript(_ visible: Edit) throws {
        guard let guide else { throw CreativeIssue.missing }
        let steps = guide.visible(in: visible).steps.sorted { $0.time < $1.time }
        var lines = [Caption]()
        for span in visible.kept {
            let group = steps.filter { $0.time >= span.start && $0.time < span.end }
            for (i, step) in group.enumerated() {
                // A click often dismisses the control it refers to. Finish the previous
                // instruction near mouse-down, before the next screen takes over.
                func boundary(_ a: GuideStep, _ b: GuideStep) -> Double {
                    if a.point != nil { return a.time + min(0.20, (b.time - a.time) / 2) }
                    return (a.time + b.time) / 2
                }
                let lower = i == 0 ? max(span.start, step.time - 5) : max(step.time - 6, boundary(group[i - 1], step))
                let upper =
                    i + 1 == group.count
                    ? min(span.end, step.time + 2.5) : min(step.time + 5, boundary(step, group[i + 1]))
                let text = step.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard upper - lower >= 0.08, !text.isEmpty else { throw CreativeIssue.invalid }
                lines.append(Caption(start: lower, end: upper, text: text))
            }
        }
        guard !lines.isEmpty else { throw CreativeIssue.empty }
        if semantic?.enabled == true || removePauses {
            manualCuts = visible.cuts
            removePauses = false
        }
        semantic = nil
        edit.voiceovers = nil
        edit.captions = corrected(lines)
        edit.style.showCaptions = true
    }

    /// Let the picture breathe around long lines. Tighten the voice interval for a short
    /// take, leaving a natural pause. Never stretch across a removed source range.
    public mutating func fitNarration(in windows: [TimeSpan]) async throws {
        var clips = edit.voiceovers ?? []
        for index in clips.indices {
            let clip = clips[index]
            guard windows.contains(where: { $0.start == clip.start && $0.end == clip.end }) else { continue }
            try Task.checkCancellation()
            let duration = try await AVURLAsset(url: clip.url).load(.duration).seconds
            guard duration.isFinite, duration > 0 else { throw CreativeIssue.invalid }
            let rate = max(0.25, min(1, (clip.end - clip.start) / duration))
            edit.setRate(rate, in: TimeSpan(start: clip.start, end: clip.end))
            clips[index].end = min(clip.end, clip.start + duration * rate)
        }
        edit.voiceovers = clips
    }
}

extension Edit {
    public mutating func setRate(_ rate: Double, in interval: TimeSpan) {
        guard interval.start >= 0, interval.end <= duration, interval.duration > 0, (0.25...8).contains(rate) else {
            return
        }
        var next = [SpeedRange]()
        for speed in speeds ?? [] {
            if speed.end <= interval.start || speed.start >= interval.end {
                next.append(speed)
            } else {
                if speed.start < interval.start {
                    next.append(.init(start: speed.start, end: interval.start, rate: speed.rate))
                }
                if speed.end > interval.end {
                    next.append(.init(start: interval.end, end: speed.end, rate: speed.rate))
                }
            }
        }
        if rate != 1 { next.append(.init(start: interval.start, end: interval.end, rate: rate)) }
        speeds = next.sorted { $0.start < $1.start }
    }
}
