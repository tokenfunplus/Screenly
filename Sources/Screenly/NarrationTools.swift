import ScreenlyCore
import SwiftUI

struct NarrationTools: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor
    @ObservedObject var cove: CoveSession
    @State private var language: CoveSession.SpeechLanguage = .english
    @State private var preferredVoice = ""
    @State private var sceneModel = ""
    @State private var useOCR = false
    @State private var confirm = false

    private var voices: [String] {
        cove.voices.map(\.id).filter { Edit.supportsVoice($0, language: language.rawValue) }
    }
    private var voice: String { voices.contains(preferredVoice) ? preferredVoice : voices.first ?? "" }
    private var vision: String {
        cove.vision.contains(where: { $0.id == sceneModel }) ? sceneModel : cove.vision.first?.id ?? ""
    }
    private var ocr: Bool { vision.isEmpty || useOCR }
    var body: some View {
        Label(L("Narration and translation"), systemImage: "waveform").font(.headline)
        GlossaryEditor(editor: editor)
        Picker(L("Output language"), selection: $language) {
            Text(L("English")).tag(CoveSession.SpeechLanguage.english)
            Text(L("Chinese")).tag(CoveSession.SpeechLanguage.chinese)
            Text(L("Japanese")).tag(CoveSession.SpeechLanguage.japanese)
        }
        if !voices.isEmpty {
            Picker(L("Local voice"), selection: Binding(get: { voice }, set: { preferredVoice = $0 })) {
                ForEach(cove.voices.filter { voices.contains($0.id) }) { Text(verbatim: $0.name).tag($0.id) }
            }
        } else {
            Text(L("Pair with speech enabled and install a compatible voice in Cove.")).foregroundStyle(Color.muted)
        }
        if !editor.edit.captions.isEmpty {
            lineTools
        }
        if let clips = editor.project.edit.voiceovers, !clips.isEmpty {
            Text(localizedFormat("%d voice clips", clips.count)).foregroundStyle(Color.muted)
            Button(L("Restore original sound")) { editor.project.edit.voiceovers = nil }
                .buttonStyle(CapsuleButton())
        }
        Divider()
        Label(L("Narrate a silent video"), systemImage: "viewfinder").font(.headline)
        if !vision.isEmpty {
            Toggle(L("Use on-device OCR with Cove chat"), isOn: $useOCR)
            if !ocr {
                Picker(L("Vision model"), selection: Binding(get: { vision }, set: { sceneModel = $0 })) {
                    ForEach(cove.vision) { Text(verbatim: $0.name).tag($0.id) }
                }
            }
        }
        Text(
            ocr
                ? L("Read visible labels locally and send them to Cove chat to draft narration.")
                : L("Send sampled frames to the selected local vision model in Cove.")
        )
        .foregroundStyle(Color.muted)
        Text(L("Uses the original screen before masking. Review the draft in Captions, then generate the voice."))
            .font(.callout).foregroundStyle(Color.muted)
        Button(L("Draft from screen")) {
            if editor.project.edit.captions.isEmpty { draft() } else { confirm = true }
        }.buttonStyle(CapsuleButton()).disabled(!cove.connected || (ocr && studio.languageModel.isEmpty))
            .confirmationDialog(L("Replace captions and narration?"), isPresented: $confirm) {
                Button(L("Replace draft"), role: .destructive) { draft() }
            }
    }

    @ViewBuilder private var lineTools: some View {
        Text(L("Edit a caption, place the playhead on it, then replace that line or dub all visible speech."))
            .foregroundStyle(Color.muted)
        if let line = editor.edit.captions.first(where: { $0.start <= editor.sourceTime && editor.sourceTime < $0.end })
        {
            Text(verbatim: line.text).lineLimit(4).padding(10).background(Color.card, in: .rect(cornerRadius: 8))
            Button(L("Revoice this line")) { dub(single: true, translate: false, speak: true) }
                .buttonStyle(CapsuleButton()).disabled(voice.isEmpty)
        }
        Button(L("Dub all captions")) { dub(single: false, translate: false, speak: true) }
            .buttonStyle(CapsuleButton(fill: .highlight, large: true)).disabled(voice.isEmpty)
        Button(L("Translate captions")) { dub(single: false, translate: true, speak: false) }
            .buttonStyle(CapsuleButton()).disabled(studio.languageModel.isEmpty || !cove.connected)
        Button(L("Translate and dub")) { dub(single: false, translate: true, speak: true) }
            .buttonStyle(CapsuleButton()).disabled(studio.languageModel.isEmpty || voice.isEmpty)
    }

    private func dub(single: Bool, translate: Bool, speak: Bool) {
        editor.pause()
        if translate {
            let key = language == .chinese ? "zh-Hans" : language.rawValue
            if editor.project.availableLanguages.contains(key) {
                studio.present(.languages)
            } else {
                studio.addLanguage(key, editor: editor, speak: speak, preferredVoice: voice)
            }
            return
        }
        let original = editor.project
        let edit = editor.edit
        let time = single ? editor.sourceTime : nil
        let folder = editor.file.deletingLastPathComponent().deletingLastPathComponent().appending(path: "Narration")
        studio.runJob(L("Preparing local narration")) {
            var updated = try await cove.dub(
                project: original, edit: edit, folder: folder, playhead: time, language: language,
                translation: nil, voice: speak ? voice : nil
            ) { studio.fraction = $0 }
            try await updated.fitNarration(
                in: edit.narrationCues(at: time).map { TimeSpan(start: $0.start, end: $0.end) })
            guard original == editor.project else { throw CreativeIssue.missing }
            editor.project = updated
        }
    }

    private func draft() {
        editor.pause()
        let original = editor.project
        let edit = editor.edit
        studio.runJob(L("Reading the screen with Cove")) {
            let captions = try await cove.describeScenes(
                edit: edit, language: language, visionID: ocr ? nil : vision,
                chatID: studio.languageModel
            ) { studio.fraction = $0 }
            guard original == editor.project else { throw CreativeIssue.missing }
            var next = original
            // Keep the current cuts when replacing the entire transcript.
            next.manualCuts = edit.cuts
            next.semantic = nil
            next.removePauses = false
            next.edit.voiceovers = nil
            next.edit.captions = next.corrected(captions)
            next.edit.style.showCaptions = true
            editor.project = next
            editor.tab = 1
        }
    }
}
