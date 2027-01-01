import AVFoundation
import ScreenlyCore
import SwiftUI

struct EditingRoom: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor
    @ObservedObject var cove: CoveSession

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                ZStack {
                    Color.black.opacity(0.27)
                    PlayerSurface(player: editor.player)
                        .padding(22).contentShape(Rectangle()).onTapGesture { editor.togglePlay() }
                    if editor.preparing { ProgressView().controlSize(.small) }
                }
                playbackBar
                Timeline(editor: editor)
            }
            Rectangle().fill(Color.hairline).frame(width: 1)
            VStack(spacing: 0) {
                Picker(L("Inspector"), selection: $editor.tab) {
                    Text(L("Style")).tag(0)
                    Text(L("Captions")).tag(1)
                    Text(L("AI Cut")).tag(3)
                    Text(L("AI Notes")).tag(2)
                }
                .labelsHidden().pickerStyle(.segmented).padding(18)
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        switch editor.tab {
                        case 1: captions
                        case 2: notes
                        case 3: SpeechEdits(studio: studio, editor: editor, cove: cove)
                        default: style
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20).padding(.bottom, 20)
                }
                Divider()
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([editor.project.edit.source])
                } label: {
                    Label(L("Show original in Finder"), systemImage: "folder")
                }.buttonStyle(.plain).foregroundStyle(Color.muted).padding(16)
            }.frame(width: 338).background(Color.white.opacity(0.018))
        }
        .overlay(alignment: .bottom) {
            if let url = studio.exported {
                HStack(spacing: 15) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.mint)
                    Text(L("Export complete"))
                    Button(L("Show in Finder")) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                    Button {
                        studio.exported = nil
                    } label: {
                        Image(systemName: "xmark").accessibilityLabel(L("Close"))
                    }.buttonStyle(.plain)
                }.padding(12).background(.thickMaterial, in: .rect(cornerRadius: 12))
                    .shadow(radius: 10).padding(14)
            }
        }
    }

    private var playbackBar: some View {
        HStack(spacing: 17) {
            Button {
                editor.seek(editor.time - 5)
            } label: {
                Image(systemName: "gobackward.5").accessibilityLabel(L("Go back 5 seconds"))
            }
            Button {
                editor.togglePlay()
            } label: {
                Image(systemName: editor.playing ? "pause.fill" : "play.fill")
                    .font(.title3).frame(width: 23, height: 24)
            }.accessibilityLabel(editor.playing ? L("Pause") : L("Play"))
                .disabled(editor.preparing).keyboardShortcut(.space, modifiers: [])
            Button {
                editor.seek(editor.time + 5)
            } label: {
                Image(systemName: "goforward.5").accessibilityLabel(L("Go forward 5 seconds"))
            }
            Text(clockText(editor.time)).monospacedDigit()
                + Text(" / " + clockText(editor.duration)).monospacedDigit().foregroundColor(.muted)
            Spacer()
            if editor.project.start > 0 || editor.project.end < editor.project.edit.duration {
                Button(L("Reset trim")) {
                    editor.project.start = 0
                    editor.project.end = editor.project.edit.duration
                }.foregroundStyle(Color.lavender)
            } else {
                Text(L("Drag the ends to trim")).foregroundStyle(Color.muted).font(.callout)
            }
        }.buttonStyle(.plain).padding(.horizontal, 22).frame(height: 52)
    }

    private var style: some View {
        VStack(alignment: .leading, spacing: 17) {
            Text(L("Background")).font(.headline)
            HStack(spacing: 9) {
                ForEach(Backdrop.allCases, id: \.rawValue) { choice in
                    let selected = choice == editor.project.edit.style.backdrop
                    Button {
                        editor.project.edit.style.backdrop = choice
                    } label: {
                        RoundedRectangle(cornerRadius: 9)
                            .fill(
                                LinearGradient(
                                    colors: choice.colors.map(Color.init(rgb:)),
                                    startPoint: .topLeading, endPoint: .bottomTrailing)
                            )
                            .frame(height: 40)
                            .overlay {
                                if choice == .none { Image(systemName: "nosign").foregroundStyle(Color.muted) }
                            }
                            .overlay(
                                RoundedRectangle(cornerRadius: 9).strokeBorder(
                                    selected ? .white : .hairline,
                                    lineWidth: selected ? 2 : 1))
                    }.buttonStyle(.plain)
                        .help(L(choice.rawValue.capitalized)).accessibilityLabel(L(choice.rawValue.capitalized))
                }
            }
            HStack {
                Text(L("Padding"))
                Spacer()
                Text(editor.project.edit.style.inset, format: .percent.precision(.fractionLength(0...1)))
                    .foregroundStyle(Color.muted)
            }
            Slider(value: $editor.project.edit.style.inset, in: 0...0.18, step: 0.005)
                .disabled(editor.project.edit.style.backdrop == .none)
            Divider()
            HStack {
                Text(L("Auto zoom")).font(.headline)
                Spacer()
                Text(String(format: "%.2f×", editor.project.edit.style.zoom)).monospacedDigit()
                    .foregroundStyle(Color.muted)
            }
            Slider(value: $editor.project.edit.style.zoom, in: 1...2.3, step: 0.05)
                .disabled(editor.edit.clicks.isEmpty)
            Toggle(L("Cursor halo"), isOn: $editor.project.edit.style.showHalo).disabled(editor.edit.motion.isEmpty)
            Toggle(L("Click highlights"), isOn: $editor.project.edit.style.showClicks).disabled(
                editor.edit.clicks.isEmpty)
            Text(
                editor.edit.clicks.isEmpty
                    ? L("Zoom and highlights use clicks captured during a Screenly recording.")
                    : L("Set zoom to 1× to keep the camera still.")
            )
            .font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            Divider()
            Toggle(L("Remove pauses"), isOn: $editor.project.removePauses)
                .disabled(editor.analysis?.silences.isEmpty != false)
            Text(pauseHint).font(.callout).foregroundStyle(Color.muted)
                .fixedSize(horizontal: false, vertical: true)
        }.toggleStyle(.switch).controlSize(.small)
    }

    private var pauseHint: String {
        if editor.loadingAudio { return L("Analyzing audio on this Mac…") }
        guard let audio = editor.analysis, !audio.waveform.isEmpty else { return L("No audio detected.") }
        if audio.silences.isEmpty { return L("No long pauses detected.") }
        let removed = editor.project.timeline(pauses: []).outputDuration - editor.duration
        if editor.project.removePauses {
            return localizedFormat("%.1f seconds cut. Review the result before export.", max(0, removed))
        }
        return localizedFormat("Quiet sections in the original: %d", audio.silences.count)
    }

    @ViewBuilder private var captions: some View {
        Text(L("Captions")).font(.headline)
        if !cove.connected || studio.speechModel.isEmpty {
            helper(L("Pair with Cove and choose a transcription model to caption this recording."))
        } else {
            Picker(L("Spoken language"), selection: $studio.speechLanguage) {
                Text(L("Automatic")).tag(CoveSession.SpeechLanguage.automatic)
                Text(L("Chinese")).tag(CoveSession.SpeechLanguage.chinese)
                Text(L("Japanese")).tag(CoveSession.SpeechLanguage.japanese)
                Text(L("English")).tag(CoveSession.SpeechLanguage.english)
            }
            Button {
                studio.transcribe(editor)
            } label: {
                Label(
                    editor.edit.captions.isEmpty ? L("Generate captions") : L("Regenerate captions"),
                    systemImage: "waveform")
            }.buttonStyle(CapsuleButton(fill: .highlight, large: true))
                .disabled(editor.loadingAudio || editor.analysis?.waveform.isEmpty != false)
            if editor.analysis?.waveform.isEmpty == true { Text(L("No audio track detected.")) }
        }
        if !editor.edit.captions.isEmpty {
            Toggle(L("Show on video"), isOn: $editor.project.edit.style.showCaptions)
                .toggleStyle(.switch).controlSize(.small)
            Text(L("Times are approximate. Regenerating replaces captions and clears AI cuts."))
                .font(.callout).foregroundStyle(Color.muted)
            LazyVStack(alignment: .leading, spacing: 10) {
                ForEach(editor.project.edit.captions.indices, id: \.self) { index in
                    let cue = editor.project.edit.captions[index]
                    let start = editor.edit.outputTime(at: cue.start)
                    if start < editor.edit.outputTime(at: cue.end) {
                        Button(clockText(start)) { editor.seek(start) }
                            .buttonStyle(.plain).foregroundStyle(Color.lavender).monospacedDigit()
                        TextField(L("Caption"), text: $editor.project.edit.captions[index].text, axis: .vertical)
                            .textFieldStyle(.plain).padding(10).background(Color.card, in: .rect(cornerRadius: 8))
                    }
                }
            }
        }
    }

    @ViewBuilder private var notes: some View {
        Text(L("Video notes")).font(.headline)
        Text(L("Generate a title, a short description and chapters from the captions in your edit."))
            .foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
        if editor.edit.subtitles.isEmpty {
            Button(L("Go to Captions")) { editor.tab = 1 }.buttonStyle(CapsuleButton())
        } else if !cove.connected || studio.languageModel.isEmpty {
            helper(L("Choose a local chat model in Cove to generate notes."))
        } else {
            Button {
                studio.writeNotes(editor)
            } label: {
                Label(L("Generate notes"), systemImage: "sparkles")
            }.buttonStyle(CapsuleButton(fill: .highlight, large: true))
        }
        if !editor.project.notes.isEmpty {
            Text(verbatim: editor.project.notes).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(editor.project.notes, forType: .string)
            } label: {
                Label(L("Copy Markdown"), systemImage: "doc.on.doc")
            }
            .buttonStyle(CapsuleButton())
        }
    }

    private func helper(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(message).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            CoveButton(studio: studio, cove: cove).buttonStyle(CapsuleButton())
        }
    }
}

private struct PlayerSurface: NSViewRepresentable {
    let player: AVPlayer
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspect
        view.layer = layer
        view.wantsLayer = true
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {
        if let layer = view.layer as? AVPlayerLayer, layer.player !== player { layer.player = player }
    }
}
