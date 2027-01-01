import ScreenlyCore
import SwiftUI

struct PrivacyReviewButton: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor
    @State private var show = false
    var body: some View {
        Button {
            editor.pause()
            show = true
        } label: {
            Label(L("Privacy review"), systemImage: "checkmark.shield")
        }.disabled(editor.loadingAudio)
            .sheet(isPresented: $show) { ReviewSheet(studio: studio, editor: editor) }
    }
}

private struct ReviewSheet: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor
    @Environment(\.dismiss) private var dismiss
    @State private var report: PrivacyReview?
    @State private var busy = false
    @State private var progress = 0.0
    @State private var failed = false
    @State private var faces = false
    @State private var audio = true

    private var canCheckAudio: Bool { studio.cove.connected && !studio.speechModel.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(L("Privacy review"), systemImage: "checkmark.shield").font(.title2.bold())
                Spacer()
                Button(L("Done")) { dismiss() }.keyboardShortcut(.cancelAction)
            }
            Text(
                L(
                    "Checks the current edit and its subtitles. Queued versions and camera overlays need a separate review."
                )
            )
            .fixedSize(horizontal: false, vertical: true).foregroundStyle(Color.muted)
            Group {
                TextField(L("Names or phrases, separated by commas"), text: $editor.privacyTerms)
                Toggle(L("Also mask faces on screen"), isOn: $faces)
                if canCheckAudio {
                    Toggle(L("Transcribe the final audio mix with Cove"), isOn: $audio)
                } else {
                    Text(L(PrivacyReview.AudioStatus.missing.rawValue)).foregroundStyle(.orange)
                }
            }.disabled(busy)
                .onChange(of: editor.privacyTerms) { report = nil }
                .onChange(of: faces) { report = nil }
                .onChange(of: audio) { report = nil }
            HStack {
                Button(busy ? L("Cancel") : L("Start review")) { busy.toggle() }
                if busy { ProgressView(value: progress) }
                if failed { Text(L("Screen check incomplete. Try again.")).foregroundStyle(.orange) }
            }
            if let report {
                Text(L(report.audioStatus.rawValue))
                if report.hasCamera { Text(L("Review the camera overlay manually.")).foregroundStyle(.orange) }
                Text(localizedFormat("%d matches · sampling can miss details", report.items.count)).font(.headline)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 9) {
                        ForEach(report.items.indices, id: \.self) { i in
                            let finding = report.items[i]
                            HStack {
                                Button {
                                    let position = editor.edit.outputTime(at: finding.sourceTime)
                                    dismiss()
                                    studio.panel = nil
                                    editor.seek(position)
                                } label: {
                                    HStack {
                                        Text(clockText(editor.edit.outputTime(at: finding.sourceTime)))
                                            .monospacedDigit()
                                        Text(L(finding.channel.rawValue))
                                    }
                                }.buttonStyle(.link)
                                Spacer()
                                if finding.covered { Text(L("Masked")).foregroundStyle(Color.muted) }
                            }
                        }
                    }
                }.frame(maxHeight: 180)
                let additions = report.items.filter { !$0.covered }.compactMap(\.mask)
                if !additions.isEmpty {
                    Button(L("Mask uncovered regions")) {
                        editor.project.edit.masks = (editor.edit.masks ?? []) + additions
                        self.report = nil
                        dismiss()
                        studio.panel = nil
                        editor.seek(editor.edit.outputTime(at: additions[0].start))
                    }.buttonStyle(CapsuleButton(fill: .highlight))
                }
            }
        }.padding(22).frame(width: 490).preferredColorScheme(.dark)
            .task(id: busy) {
                guard busy else { return }
                report = nil
                progress = 0
                failed = false
                let snapshot = editor.edit
                do {
                    let terms = editor.privacyTerms.components(
                        separatedBy: CharacterSet(charactersIn: ",\u{FF0C}\u{3001}")
                    ).map { $0.trimmingCharacters(in: .whitespaces) }
                    let result = try await PrivacyReview.run(
                        edit: snapshot, terms: terms, faces: faces, cove: studio.cove,
                        model: audio && canCheckAudio ? studio.speechModel : nil, language: studio.speechLanguage
                    ) { value in
                        Task { @MainActor in progress = value }
                    }
                    try Task.checkCancellation()
                    guard snapshot == editor.edit else { throw CreativeIssue.missing }
                    report = result
                } catch {
                    guard !Task.isCancelled else { return }
                    failed = true
                }
                busy = false
            }
    }
}
