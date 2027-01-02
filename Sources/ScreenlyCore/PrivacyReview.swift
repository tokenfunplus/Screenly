import AVFoundation
import Foundation

public struct PrivacyReview: Sendable {
    public enum Channel: String, Sendable {
        case picture = "Screen"
        case subtitle = "Caption"
        case speech = "Mixed audio"
        case shortcut = "Keyboard shortcut"
        case branding = "Brand text"
    }
    public enum AudioStatus: String, Sendable {
        case skipped = "Audio review turned off"
        case missing = "Audio not checked. Connect a Cove transcription model."
        case none = "No audio track"
        case quiet = "No speech detected in the mix"
        case checked = "Mixed audio checked with Cove"
        case failed = "Audio check incomplete. Review the mix manually."
    }

    public struct Finding: Sendable {
        public let channel: Channel
        public let sourceTime: Double
        public let mask: PrivacyMask?
        public let covered: Bool
    }
    public let items: [Finding]
    public let audioStatus: AudioStatus
    public let hasCamera: Bool

    init(edit: Edit, masks: [PrivacyMask], terms: [String], audio: [Caption], status: AudioStatus) {
        var rows = [Finding]()
        func add(_ channel: Channel, _ time: Double, mask: PrivacyMask? = nil, covered: Bool = false) {
            rows.append(Finding(channel: channel, sourceTime: time, mask: mask, covered: covered))
        }
        for mask in masks {
            let covered = (edit.masks ?? []).contains { existing in
                guard existing.start <= mask.start, existing.end >= mask.end else { return false }
                return existing.covers(mask)
            }
            add(.picture, mask.start, mask: mask, covered: covered)
        }
        for i in edit.spokenLines {
            let cue = edit.captions[i]
            if FrameReview.sensitive(cue.text, terms: terms) { add(.subtitle, cue.start) }
        }
        if edit.style.showShortcuts != false {
            for cue in edit.capture?.shortcuts ?? []
            where edit.outputTime(at: cue.end) > edit.outputTime(at: cue.start)
                && FrameReview.sensitive(cue.text, terms: terms)
            { add(.shortcut, cue.start) }
        }
        for brand in [edit.style.brand, edit.style.openingTitle, edit.style.closingTitle].compactMap({ $0 })
        where FrameReview.sensitive(brand, terms: terms) {
            add(
                .branding,
                brand == edit.style.closingTitle
                    ? edit.sourceTime(at: max(0, edit.outputDuration - 1)) : (edit.kept.first?.start ?? 0))
        }
        for cue in audio where FrameReview.sensitive(cue.text, terms: terms) {
            add(.speech, edit.sourceTime(at: cue.start))
        }
        items = rows.sorted { $0.sourceTime < $1.sourceTime }
        audioStatus = status
        hasCamera = edit.capture?.camera != nil && edit.style.showCamera != false
    }

    /// Render only the retained audio, including replacement narration and gain changes.
    static func exportMix(_ edit: Edit, to file: URL) async throws -> Bool {
        let movie = try await Renderer.prepare(edit, options: .init())
        guard !movie.asset.tracks(withMediaType: .audio).isEmpty else { return false }
        guard let session = AVAssetExportSession(asset: movie.asset, presetName: AVAssetExportPresetAppleM4A)
        else { throw AudioIssue.decode }
        session.audioMix = movie.mix
        try await session.export(to: file, as: .m4a)
        return true
    }

    @MainActor
    public static func run(
        edit: Edit, terms: [String], faces: Bool, cove: CoveSession, model: String?,
        language: CoveSession.SpeechLanguage, progress: @escaping @Sendable (Double) -> Void
    ) async throws -> Self {
        let masks = try await FrameReview(url: edit.source).scan(edit: edit, faces: faces, terms: terms) {
            progress(0.75 * $0)
        }
        var audio = [Caption]()
        var status: AudioStatus = model == nil && cove.connected && !cove.speechModels.isEmpty ? .skipped : .missing
        if let model, !model.isEmpty, cove.connected {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
                UUID().uuidString, isDirectory: true)
            do {
                try FileManager.default.createDirectory(
                    at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
                defer { try? FileManager.default.removeItem(at: folder) }
                let file = folder.appendingPathComponent("mix.m4a")
                if try await exportMix(edit, to: file) {
                    audio = try await cove.transcribe(url: file, modelID: model, language: language) {
                        progress(0.75 + 0.25 * $0)
                    }
                    status = audio.isEmpty ? .quiet : .checked
                } else {
                    status = .none
                }
            } catch AudioIssue.noSpeech { status = .quiet } catch {
                try Task.checkCancellation()
                status = .failed
            }
        }
        try Task.checkCancellation()
        progress(1)
        return Self(edit: edit, masks: masks, terms: terms, audio: audio, status: status)
    }
}
