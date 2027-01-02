import ScreenlyCore
import SwiftUI

struct SourcePanel: View {
    @ObservedObject var studio: Studio
    @State private var search = ""
    var filtered: [CaptureSource] {
        studio.sources.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(studio.mode == .window ? L("Choose a window") : L("Choose a display"))
                .font(.title2.weight(.semibold))
            if studio.mode == .region { Text(L("Drag to select an area on the display. Press Esc to cancel.")) }
            if studio.mode == .window {
                TextField(L("Find a window"), text: $search).textFieldStyle(.roundedBorder)
            }
            if filtered.isEmpty { Text(L("No matching sources.")).foregroundStyle(.secondary).padding() }
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(filtered) { source in
                        Button {
                            studio.select(source)
                        } label: {
                            HStack {
                                Image(systemName: source.kind.symbol).font(.title3).foregroundStyle(Color.lavender)
                                Text(source.name).lineLimit(1).truncationMode(.middle)
                                Spacer()
                                Text(source.sizeLabel).monospacedDigit().foregroundStyle(Color.muted)
                            }.frame(maxWidth: .infinity).contentShape(Rectangle())
                        }.buttonStyle(CapsuleButton())
                    }
                }
            }.frame(height: min(330, CGFloat(studio.sources.count) * 39))
            HStack {
                Spacer()
                Button(L("Cancel")) { studio.panel = nil }.keyboardShortcut(.cancelAction)
            }
        }.padding(26).frame(width: 500)
    }
}

struct ConnectionPanel: View {
    @ObservedObject var studio: Studio
    @ObservedObject var cove: CoveSession
    @State private var code = ""

    var body: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 19) {
                Label(cove.connected ? L("Cove on this Mac") : L("Connect to Cove"), systemImage: "sparkles")
                    .font(.title2.weight(.semibold))
                if cove.connected { settings } else { pairing }
                HStack {
                    if cove.connected {
                        Button(cove.disconnectPending ? L("Retry disconnect") : L("Disconnect")) {
                            studio.runJob(L("Disconnecting")) {
                                try await cove.disconnect()
                                studio.updateModels()
                            }
                        }
                        if !cove.disconnectPending {
                            Button(L("Refresh models")) {
                                studio.runJob(L("Refreshing models")) {
                                    try await cove.refresh()
                                    studio.updateModels()
                                }
                            }
                        }
                    }
                    Spacer()
                    Button(cove.connected ? L("Done") : L("Cancel")) { studio.panel = nil }
                        .keyboardShortcut(.cancelAction)
                    if !cove.connected {
                        Button(L("Connect")) { pair() }
                            .keyboardShortcut(.defaultAction).disabled(code.isEmpty)
                    }
                }
            }.disabled(studio.running).padding(28).frame(width: 468)
            if studio.running { JobView(studio: studio) }
        }
    }

    private func pair() {
        let value = code
        code = ""
        studio.runJob(L("Pairing with Cove")) {
            try await cove.connect(code: value)
            studio.updateModels()
        }
    }

    private var pairing: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L("Choose the tools you need before pairing. For narration, also select Local voice synthesis."))
            Text(
                L(
                    "1. In Cove, open Settings → General → Desktop apps.\n2. Enable Audio transcription, name the connection Screenly and click Create desktop code.\n3. Paste the single-use code below."
                )
            )
            .lineSpacing(5).foregroundStyle(Color.muted)
            SecureField(L("Desktop pairing code"), text: $code)
                .textFieldStyle(.roundedBorder).controlSize(.large)
            Text(L("Codes expire in five minutes. Pair again after Cove restarts or after 12 hours."))
                .font(.callout).foregroundStyle(Color.muted)
        }.fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var settings: some View {
        if cove.disconnectPending {
            Text(L("Cove has not confirmed disconnection. Retry, or revoke this connection in Cove."))
        } else {
            VStack(alignment: .leading, spacing: 16) {
                ModelReadiness(cove: cove)
                if !cove.transcriptionGranted {
                    Text(L("To generate captions, disconnect and pair again with Audio transcription enabled."))
                } else if cove.speechModels.isEmpty {
                    Text(L("Install a transcription model in Cove, then refresh models."))
                } else {
                    Picker(L("Transcription"), selection: $studio.speechModel) {
                        ForEach(cove.speechModels) { model in Text(model.name).tag(model.id) }
                    }
                }
                if cove.chatModels.isEmpty {
                    Text(L("Install a local chat model in Cove for AI edits and notes."))
                } else {
                    Picker(L("Writing"), selection: $studio.languageModel) {
                        ForEach(cove.chatModels) { model in Text(model.name).tag(model.id) }
                    }
                }
                Text(
                    L(
                        "Only requested jobs send audio, text or sampled video frames to local Cove models. Enable speech, timing, vision or image generation when pairing to use those tools."
                    )
                )
                .font(.callout).foregroundStyle(Color.muted)
            }.fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct ExportPanel: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor
    @State private var format = "mp4"
    @State private var options = DeliveryOptions()
    @State private var batch = false

    var blocked: Bool {
        (format == "gif" && editor.duration > Renderer.gifLimit)
            || (format == "srt" && editor.edit.subtitles.isEmpty)
    }

    var disabled: Bool {
        blocked || editor.loadingAudio && editor.project.removePauses
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(L("Export")).font(.title2.weight(.semibold))
                Spacer()
                Text(clockText(editor.duration)).foregroundStyle(Color.muted).monospacedDigit()
            }
            HStack {
                Label(L("Video tutorial"), systemImage: "film").foregroundStyle(Color.lavender)
                Spacer()
                Button(L("Quality check")) { studio.panel = .quality }
                Button(L("Versions")) { studio.panel = .languages }
            }
            Picker(L("Format"), selection: $format) {
                Text("MP4").tag("mp4")
                Text("GIF").tag("gif")
                Text(L("Subtitles")).tag("srt")
            }.pickerStyle(.segmented).labelsHidden()
            if format == "mp4" {
                Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 10) {
                    GridRow {
                        Text(L("Maximum edge"))
                        Picker(L("Maximum edge"), selection: $options.longEdge) {
                            ForEach([1280, 1920, 2560, 3840], id: \.self) { edge in
                                Text(verbatim: "\(edge) px").tag(edge)
                            }
                        }.labelsHidden()
                        Picker(L("Frame rate"), selection: $options.frameRate) {
                            ForEach([24, 25, 30, 50, 60], id: \.self) { rate in
                                Text(verbatim: "\(rate) fps").tag(rate)
                            }
                        }.labelsHidden()
                    }
                    GridRow {
                        Text(L("Encoder"))
                        Picker(L("Encoder"), selection: $options.codec) {
                            ForEach(VideoCodec.allCases, id: \.self) { Text(verbatim: $0.rawValue).tag($0) }
                        }.labelsHidden()
                        Picker(L("Bitrate"), selection: $options.megabits) {
                            Text(L("Automatic")).tag(0)
                            ForEach([2, 4, 8, 12, 20, 40, 60, 80], id: \.self) { rate in
                                Text(verbatim: "\(rate) Mbps").tag(rate)
                            }
                        }.labelsHidden()
                    }
                }
            }
            Group {
                switch format {
                case "gif":
                    Text(
                        blocked
                            ? L("Trim the movie to 30 seconds or less for GIF export.")
                            : L("Looping animation without sound. Up to 720 pixels at 10 fps."))
                case "srt":
                    Text(
                        blocked
                            ? L("Create captions before exporting subtitles.")
                            : L("SubRip captions with timestamps adjusted to match your edits."))
                default:
                    Text(
                        L(
                            "The movie includes the audio mix and any visible subtitles. Smaller sources stay at their original resolution."
                        ))
                }
            }.fixedSize(horizontal: false, vertical: true).foregroundStyle(blocked ? .orange : Color.muted)
            HStack {
                Button(L("Export for platforms")) { batch = true }.disabled(editor.loadingAudio)
                    .sheet(isPresented: $batch) {
                        PlatformDelivery(studio: studio, edit: editor.edit, options: options)
                    }
                Spacer()
                PrivacyReviewButton(studio: studio, editor: editor)
            }
            if !studio.deliveries.isEmpty {
                Divider()
                HStack {
                    Text(L("Export queue")).font(.headline)
                    Spacer()
                    Button(L("Run queue")) { studio.deliver(studio.deliveries) }.disabled(studio.backgroundJob != nil)
                }
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(studio.deliveries) { delivery in
                            HStack {
                                Text(verbatim: delivery.url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                                Spacer()
                                Text(clockText(delivery.edit.outputDuration)).monospacedDigit()
                                Button {
                                    studio.deliveries.removeAll { $0.id == delivery.id }
                                } label: {
                                    Image(systemName: "trash").accessibilityLabel(L("Remove from queue"))
                                }
                                .buttonStyle(.plain).disabled(studio.backgroundJob == delivery.id)
                            }
                        }
                    }.padding(.trailing, 10)
                }.frame(height: min(108, CGFloat(studio.deliveries.count) * 26))
            }
            HStack {
                Button(L("Add to queue…")) { studio.export(editor, ext: format, options: options, queue: true) }
                    .disabled(disabled)
                Spacer()
                Button(L("Cancel")) { studio.panel = nil }.keyboardShortcut(.cancelAction)
                Button(L("Save As…")) { studio.export(editor, ext: format, options: options) }
                    .keyboardShortcut(.defaultAction).disabled(disabled)
            }
        }.frame(width: 416).padding(26)
    }
}
