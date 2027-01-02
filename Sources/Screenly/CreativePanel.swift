import ScreenlyCore
import SwiftUI

struct CreativePanel: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor
    @ObservedObject var cove: CoveSession
    @State private var section = 0
    @State private var request = ""
    @State private var plan: AssistantPlan?
    @State private var snapshot: Project?
    @State private var style = CutStyle.clean
    @State private var fillers = "um, uh, you know"
    @State private var faces = false
    @State private var maskCount: Int?
    @State private var cleanSpeech = true
    @State private var includeNotes = false
    @State private var shortLength = 30
    @State private var pickHighlight = false
    private var pauses: [TimeSpan] { editor.analysis?.silences ?? [] }
    private var canWrite: Bool { cove.connected && !studio.languageModel.isEmpty }
    var body: some View {
        Picker(L("Studio AI"), selection: $section) {
            Text(L("Edit")).tag(0)
            Text(L("Voice")).tag(1)
            Text(L("Privacy")).tag(2)
        }.labelsHidden().pickerStyle(.segmented)
        if section != 2 && !cove.connected {
            CoveButton(studio: studio, cove: cove).buttonStyle(CapsuleButton())
        }
        switch section {
        case 1: NarrationTools(studio: studio, editor: editor, cove: cove)
        case 2: privacy
        default:
            montage
            WaitTools(studio: studio, editor: editor)
            Divider()
            CameraTools(studio: studio, editor: editor, cove: cove)
            Divider()
            assistant
            Divider()
            Label(L("Custom filler words"), systemImage: "text.badge.minus").font(.headline)
            TextField(L("Comma-separated words or phrases"), text: $fillers, axis: .vertical)
            Text(L("Review estimated word cuts before export. Undo restores the previous edit."))
                .font(.callout).foregroundStyle(Color.muted)
            Button(L("Cut matching words")) {
                do {
                    editor.pause()
                    editor.project = try editor.project.cleaningFillers(fillers, pauses: pauses)
                } catch { studio.issue = error.localizedDescription }
            }.disabled(editor.edit.captions.isEmpty || fillers.isEmpty).buttonStyle(CapsuleButton())
        }
    }

    @ViewBuilder private var montage: some View {
        Label(L("Automatic edit"), systemImage: "wand.and.stars").font(.headline)
        Picker(L("Approach"), selection: $style) {
            ForEach(CutStyle.allCases, id: \.self) { Text(L($0.rawValue)).tag($0) }
        }
        Text(styleHint).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
        if style == .social {
            Picker(L("Maximum length"), selection: $shortLength) {
                ForEach([15, 30, 60], id: \.self) { Text(verbatim: "\($0) s").tag($0) }
            }.pickerStyle(.segmented)
            Toggle(L("Ask Cove to choose the highlight"), isOn: $pickHighlight).disabled(!canWrite)
        }
        Toggle(L("Transcribe and clean speech with Cove"), isOn: $cleanSpeech)
        Toggle(L("Include notes and chapters"), isOn: $includeNotes)
        let missing = cleanSpeech && editor.edit.captions.isEmpty && studio.speechModel.isEmpty
        if ((cleanSpeech || includeNotes) && !canWrite) || missing {
            Text(L("Select an available local model in Connect Cove.")).foregroundStyle(Color.muted)
        }
        Button {
            automatic()
        } label: {
            Label(L("Create first cut"), systemImage: "sparkles")
        }.buttonStyle(CapsuleButton(fill: .highlight, large: true))
            .disabled(editor.loadingAudio || ((cleanSpeech || includeNotes) && !canWrite) || missing)
    }

    private var styleHint: String {
        switch style {
        case .natural: L("Keep pauses and fillers. Remove repeated takes and mistakes.")
        case .clean: L("Remove mistakes, repeats and fillers. Keep natural pauses.")
        case .fast: L("Clean speech and remove quiet sections.")
        case .tutorial: L("Protect clicks and screen changes during pauses. Highlight each step.")
        case .demo: L("Use cinematic zoom. Speed up long inactive waits by 4×.")
        case .social: L("Frame a busy moment vertically with animated captions.")
        }
    }

    private func automatic() {
        editor.pause()
        let original = editor.project
        studio.runJob(L("Preparing the first cut")) {
            var next = original
            let feedback: @Sendable (Double) -> Void = { [weak studio] ratio in
                Task { @MainActor in studio?.fraction = ratio }
            }
            if cleanSpeech && next.edit.captions.isEmpty {
                let cues = try await cove.transcribe(
                    url: next.edit.source, modelID: studio.speechModel,
                    language: studio.speechLanguage, progress: feedback)
                next.replaceCaptions(next.corrected(cues))
            }
            var decisions: SemanticEdit?
            if cleanSpeech && next.speechForEditing.spokenLines.count >= 2 {
                decisions = try await cove.semanticEdit(
                    edit: next.speechForEditing, modelID: studio.languageModel, progress: feedback)
            }
            studio.fraction = nil
            var active =
                next.edit.clicks.map(\.time) + (next.edit.capture?.markers ?? [])
                + (next.edit.capture?.focus ?? []).map(\.time)
            if style == .tutorial || style == .demo {
                let analysis = FrameReview(url: next.edit.source, edge: 160)
                let speech =
                    decisions?.decisions.compactMap { item -> TimeSpan? in
                        guard next.edit.captions.indices.contains(item.id) else { return nil }
                        let cue = next.edit.captions[item.id]
                        return .init(start: cue.start, end: cue.end)
                    } ?? []
                active += try await analysis.activity(in: pauses + speech)
            }
            var highlight: Double?
            if style == .social && pickHighlight && canWrite {
                var selected = next
                if let decisions { try selected.apply(decisions) }
                selected.removePauses = true
                let edit = selected.timeline(pauses: pauses)
                if edit.outputDuration > Double(shortLength) {
                    guard !edit.spokenLines.isEmpty else { throw CreativeIssue.empty }
                    let prompt = try AssistantPlan.prompt(
                        request:
                            "Find the single most useful opening sentence for a \(shortLength)-second highlight. Use the find action with exactly one line.",
                        edit: edit)
                    let reply = try await cove.write(prompt, modelID: studio.languageModel)
                    let plan = try AssistantPlan.parse(reply, edit: edit)
                    guard plan.action == .find, plan.indices.count == 1, let index = plan.indices.first else {
                        throw CreativeIssue.invalid
                    }
                    highlight = edit.captions[index].start
                }
            }
            next = try next.autoStyle(
                style, decisions: decisions, pauses: pauses, active: active, shortSeconds: Double(shortLength),
                highlight: highlight)
            if includeNotes {
                next.notes = try await cove.notes(edit: next.timeline(pauses: pauses), modelID: studio.languageModel)
            }
            try Task.checkCancellation()
            guard original == editor.project else { throw CreativeIssue.missing }
            editor.project = next
            editor.seek(0)
        }
    }

    @ViewBuilder private var assistant: some View {
        Label(L("Ask Cove to edit"), systemImage: "bubble.left.and.text.bubble.right").font(.headline)
        TextField(L("Find the pricing demo or trim the first 5 seconds"), text: $request, axis: .vertical)
            .lineLimit(2...6).onChange(of: request) { plan = nil }
        Text(
            L(
                "Find, cut, keep or zoom on caption lines, trim, remove pauses or switch to portrait. Long transcripts are sampled."
            )
        )
        .foregroundStyle(Color.muted).font(.callout)
        Button(L("Preview suggestion")) {
            editor.pause()
            let original = editor.project
            let edit = editor.edit
            plan = nil
            studio.runJob(L("Planning the edit")) {
                if let literal = try AssistantPlan.explicitTrim(request, edit: edit) {
                    snapshot = original
                    plan = literal
                    return
                }
                let prompt = try AssistantPlan.prompt(request: request, edit: edit)
                let response = try await cove.write(prompt, modelID: studio.languageModel)
                let choice = try AssistantPlan.parse(response, edit: edit)
                try Task.checkCancellation()
                snapshot = original
                plan = choice
            }
        }.disabled(!canWrite || request.isEmpty || editor.loadingAudio).buttonStyle(CapsuleButton())
        if let plan, let snapshot, snapshot == editor.project {
            Text(plan.title).font(.headline)
            ForEach(plan.indices, id: \.self) { index in
                if editor.edit.captions.indices.contains(index) {
                    let cue = editor.edit.captions[index]
                    let time = editor.edit.outputTime(at: cue.start)
                    Button {
                        editor.seek(time)
                    } label: {
                        HStack(alignment: .top) {
                            Text(clockText(time)).monospacedDigit().foregroundStyle(Color.lavender)
                            Text(verbatim: cue.text).lineLimit(3)
                        }
                    }.buttonStyle(.plain)
                }
            }
            if plan.action != .find {
                if let proposed = try? plan.apply(to: snapshot, pauses: pauses) {
                    let duration = proposed.timeline(pauses: pauses).outputDuration
                    Text(clockText(editor.duration) + " → " + clockText(duration)).monospacedDigit()
                    Button(L("Apply suggestion")) {
                        editor.pause()
                        editor.project = proposed
                        self.plan = nil
                    }.buttonStyle(CapsuleButton(fill: .highlight))
                } else {
                    Text(L("No safe edit was found. Try a more specific request."))
                }
            }
        }
    }

    @ViewBuilder private var privacy: some View {
        Label(L("Find sensitive details"), systemImage: "eye.slash").font(.headline)
        Text(
            L(
                "Scan sampled screen frames on this Mac for emails, phone numbers, tokens and private links. Include names below."
            ))
        TextField(L("Names or phrases, separated by commas"), text: $editor.privacyTerms, axis: .vertical)
        Toggle(L("Also mask faces on screen"), isOn: $faces)
        Text(
            L(
                "Detected text uses strong Gaussian blur. Use solid masks for secrets. Review the full video, audio and captions before sharing."
            )
        )
        .font(.callout).foregroundStyle(Color.muted)
        Button {
            editor.pause()
            let original = editor.project
            let edit = editor.edit
            maskCount = nil
            studio.runJob(L("Scanning frames locally")) {
                let scanner = FrameReview(url: edit.source)
                let list = editor.privacyTerms.components(separatedBy: CharacterSet(charactersIn: ",\u{FF0C}\u{3001}"))
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                let new = try await scanner.scan(edit: edit, faces: faces, terms: list) { [weak studio] value in
                    Task { @MainActor in studio?.fraction = value }
                }
                try Task.checkCancellation()
                guard original == editor.project else { throw CreativeIssue.missing }
                let previous = original.edit.masks ?? []
                let additions = new.filter { !previous.contains($0) }
                maskCount = additions.count
                if let first = additions.first {
                    editor.project.edit.masks = previous + additions
                    editor.seek(edit.outputTime(at: first.start))
                }
            }
        } label: {
            Label(L("Scan and add masks"), systemImage: "viewfinder")
        }.buttonStyle(CapsuleButton(fill: .highlight, large: true))
        if let maskCount { Text(localizedFormat("Added %d masks", maskCount)) }
        Divider()
        PrivacyReviewButton(studio: studio, editor: editor)
        PrivacyTools(editor: editor)
    }
}
