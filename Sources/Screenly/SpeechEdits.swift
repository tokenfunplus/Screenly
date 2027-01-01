import ScreenlyCore
import SwiftUI

struct SpeechEdits: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor
    @ObservedObject var cove: CoveSession

    @State private var comparison: CutComparison?
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(L("AI speech edit"), systemImage: "scissors").font(.headline)
            Text(
                L(
                    "Cove finds false starts, repeats and filler in your captions. It cuts whole lines. Review the result before exporting."
                )
            )
            .foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            if editor.project.edit.captions.count < 2 {
                if !editor.project.edit.captions.isEmpty {
                    Text(L("Generate at least two captions to edit speech.")).foregroundStyle(Color.muted)
                }
                Button(L("Go to Captions")) { editor.tab = 1 }.buttonStyle(CapsuleButton())
            } else if !cove.connected || studio.languageModel.isEmpty {
                Text(L("Choose a local chat model in Cove to edit speech.")).foregroundStyle(Color.muted)
                CoveButton(studio: studio, cove: cove).buttonStyle(CapsuleButton())
            } else {
                Button {
                    studio.cutSpeech(editor)
                } label: {
                    Label(editor.project.semantic == nil ? L("Auto cut") : L("Analyze again"), systemImage: "sparkles")
                }.buttonStyle(CapsuleButton(fill: .highlight, large: true))
            }
            if let edit = editor.project.semantic {
                Divider()
                if edit.decisions.isEmpty {
                    Text(L("No unnecessary speech found.")).foregroundStyle(Color.muted)
                } else {
                    Toggle(
                        L("Apply AI cuts"),
                        isOn: Binding(get: { edit.enabled }, set: { editor.project.semantic?.enabled = $0 })
                    )
                    .toggleStyle(.switch).controlSize(.small)
                    let active = edit.decisions.filter(\.remove).count
                    let saved = editor.project.speechCutDuration
                    Text(localizedFormat("%d selected · %.1f s removed", active, saved))
                        .foregroundStyle(Color.lavender).monospacedDigit()
                    Text(L("Uncheck a line to restore it. Times refer to the original recording."))
                        .font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(edit.decisions.indices, id: \.self) { index in
                            let item = edit.decisions[index]
                            let cue = editor.project.edit.captions[item.id]
                            HStack(alignment: .top, spacing: 9) {
                                Toggle(
                                    L("Cut line"),
                                    isOn: Binding(
                                        get: { item.remove },
                                        set: { value in
                                            editor.project.semantic?.decisions[index].remove = value
                                        })
                                ).labelsHidden().toggleStyle(.checkbox).disabled(!edit.enabled)
                                VStack(alignment: .leading, spacing: 7) {
                                    HStack {
                                        Text(item.reason.title).font(.caption.weight(.semibold)).foregroundStyle(
                                            Color.lavender)
                                        Spacer()
                                        Button(clockText(cue.start)) {
                                            editor.pause()
                                            editor.seek(max(0, editor.edit.outputTime(at: cue.start) - 0.5))
                                        }.buttonStyle(.plain).monospacedDigit().foregroundStyle(Color.muted)
                                    }
                                    Button(L("Compare this cut")) {
                                        editor.pause()
                                        comparison = CutComparison(
                                            project: editor.project, pauses: editor.analysis?.silences ?? [],
                                            line: item.id)
                                        if comparison == nil {
                                            studio.issue = L("This cut has no playable transition.")
                                        }
                                    }.buttonStyle(.link).disabled(editor.loadingAudio)
                                    Text(verbatim: cue.text).strikethrough(item.remove && edit.enabled)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.card, in: .rect(cornerRadius: 10))
                        }
                    }
                    Button(L("Clear AI cuts")) { editor.project.semantic = nil }
                        .buttonStyle(CapsuleButton())
                }
            }
        }.sheet(isPresented: Binding(get: { comparison != nil }, set: { if !$0 { comparison = nil } })) {
            if let comparison { ComparisonPlayer(pair: comparison) }
        }
    }
}

extension SemanticEdit.Reason {
    fileprivate var title: String {
        switch self {
        case .mistake: L("False start")
        case .repetition: L("Repeat")
        case .filler: L("Filler")
        }
    }
}
