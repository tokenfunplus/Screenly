import AppKit
import ScreenlyCore
import SwiftUI

/// Advance by spoken units rather than pixels. The meter gates pauses and its envelope
/// estimates cadence. No transcription, device session or retained audio is needed.
struct PromptPace {
    var lastTime: Double?
    var lastSound = -1.0
    var lastPeak = -1.0
    var high = false
    var rate = 1.0
    var units = 0.0

    mutating func tick(at time: Double, meter: Double?, wordsPerMinute: Double) {
        defer { lastTime = time }
        guard let lastTime, time > lastTime else { return }
        if let meter {
            if meter > 0.25 { lastSound = time }
            if meter > 0.45 && !high {
                let interval = time - lastPeak
                if (0.16...0.9).contains(interval) {
                    let normalized = min(1.4, max(0.65, 0.36 / interval))
                    rate = rate * 0.75 + normalized * 0.25
                }
                lastPeak = time
                high = true
            } else if meter < 0.32 {
                high = false
            }
            if time - lastSound > 0.45 { return }
        }
        units += min(time - lastTime, 0.25) * wordsPerMinute / 60 * (meter == nil ? 1 : rate)
    }
}

struct PromptCue: Equatable {
    var text: String
    var units: Double

    static func split(_ script: String) -> [PromptCue] {
        var result = [PromptCue]()
        var line = ""
        var width = 0
        func finish() {
            let value = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty {
                let wide = value.filter { !$0.isASCII }.count
                let words = value.split(whereSeparator: \.isWhitespace).count
                result.append(.init(text: value, units: max(2, Double(max(words, wide / 2)))))
            }
            width = 0
            line = ""
        }
        for character in script {
            if character.isNewline {
                finish()
                continue
            }
            line.append(character)
            width += character.isASCII ? 1 : 2
            if ".!?\u{3002}\u{ff01}\u{ff1f}".contains(character) || width >= 65
                || (width >= 44 && character.isWhitespace)
            {
                finish()
            }
        }
        finish()
        return result
    }
}

@MainActor
final class RecordingHUD: ObservableObject {
    @Published var floating = true
    @Published var showScript = false
    @Published var script = ""
    @Published var followSpeech = true
    @Published var wordsPerMinute = 135.0
    private var panel: NSPanel?

    func present(studio: Studio) {
        guard panel == nil, floating || showScript, let recording = studio.recording else { return }
        let cues = showScript ? PromptCue.split(script) : []
        let size = NSSize(width: cues.isEmpty ? 328 : 470, height: cues.isEmpty ? 52 : 196)
        let bounds = recording.source.annotationBounds
        let screen =
            NSScreen.screens.first { screen in
                guard let bounds else { return false }
                return screen.frame.contains(.init(x: bounds.midX, y: bounds.midY))
            } ?? NSScreen.main
        guard let space = screen?.visibleFrame else { return }
        let frame = NSRect(
            x: space.midX - size.width / 2, y: space.maxY - size.height - 16, width: size.width, height: size.height)
        let panel = NSPanel(
            contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: RecordingBar(studio: studio, hud: self, cues: cues))
        panel.orderFrontRegardless()
        self.panel = panel
    }

    func dismiss() {
        panel?.orderOut(nil)
        panel?.contentView = nil
        panel = nil
    }
}

private struct RecordingBar: View {
    @ObservedObject var studio: Studio
    @ObservedObject var hud: RecordingHUD
    let cues: [PromptCue]
    @State private var index = 0
    @State private var reading = true
    @State private var pace = PromptPace()

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: "line.3.horizontal").foregroundStyle(.secondary)
                    .gesture(WindowDragGesture())
                Circle().fill(studio.phase == .recording ? Color.record : Color.orange).frame(width: 8, height: 8)
                TimelineView(.periodic(from: .now, by: 0.2)) { _ in
                    Text(clockText(studio.recording?.time ?? 0)).font(.body.monospacedDigit())
                }
                Spacer(minLength: 0)
                action(
                    studio.phase == .paused ? "play.fill" : "pause.fill",
                    studio.phase == .paused ? L("Resume") : L("Pause")
                ) { studio.togglePause() }
                action("flag", L("Add marker")) { studio.addMarker() }.disabled(studio.phase != .recording)
                action("pencil.tip", L("Pen")) { studio.annotate(.pen) }.disabled(studio.phase != .recording)
                action("stop.fill", L("Stop recording")) { studio.stopRecording() }.foregroundStyle(Color.record)
                action("xmark", L("Hide controls")) { hud.dismiss() }
            }.disabled(!studio.recordingActive)
            if !cues.isEmpty {
                Divider()
                Text(verbatim: cues[index].text)
                    .font(.system(size: 22, weight: .medium)).multilineTextAlignment(.center)
                    .lineLimit(3).minimumScaleFactor(0.62).frame(maxWidth: .infinity, maxHeight: .infinity)
                HStack(spacing: 12) {
                    action("chevron.left", L("Previous cue")) { move(index - 1) }.disabled(index == 0)
                    Text("\(index+1) / \(cues.count)").monospacedDigit()
                    action("chevron.right", L("Next cue")) { move(index + 1) }.disabled(index + 1 == cues.count)
                    ProgressView(value: min(1, pace.units / cues[index].units)).tint(Color.lavender)
                    action(reading ? "pause.circle" : "play.circle", L("Toggle scrolling")) { reading.toggle() }
                }
            }
        }
        .buttonStyle(.plain).padding(.horizontal, 16).padding(.vertical, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.hairline))
        .task {
            guard !cues.isEmpty else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
                guard reading, studio.phase == .recording, let take = studio.recording else { continue }
                pace.tick(
                    at: take.time, meter: hud.followSpeech && take.microphone ? take.meter : nil,
                    wordsPerMinute: hud.wordsPerMinute)
                if pace.units >= cues[index].units {
                    if index + 1 < cues.count {
                        move(index + 1)
                    } else {
                        reading = false
                        pace.units = 0
                    }
                }
            }
        }
    }

    private func action(_ icon: String, _ name: String, run: @escaping () -> Void) -> some View {
        Button(action: run) { Image(systemName: icon).frame(width: 21, height: 25).contentShape(Rectangle()) }
            .accessibilityLabel(name).help(name)
    }

    private func move(_ target: Int) {
        guard cues.indices.contains(target) else { return }
        index = target
        pace.units = 0
    }
}

struct PromptSetup: View {
    @ObservedObject var studio: Studio
    @ObservedObject var hud: RecordingHUD
    @State private var topic = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(L("Teleprompter"), systemImage: "text.alignleft").font(.headline)
                Spacer()
                Button(L("Done")) { dismiss() }.keyboardShortcut(.defaultAction)
            }
            Toggle(L("Show script while recording"), isOn: $hud.showScript)
            HStack {
                TextField(L("Topic or outline"), text: $topic)
                Button(L("Draft with Cove")) {
                    let input = topic.trimmingCharacters(in: .whitespacesAndNewlines)
                    let target = InterfaceLanguage.current.resolved
                    let original = hud.script
                    dismiss()
                    studio.runJob(L("Writing with Cove")) {
                        let prompt = """
                            Produce a short spoken tutorial script in language \(target) based only on the outline below.
                            Use plain text with one short sentence per line. No headings or formatting.
                            \(input.prefix(2400))
                            """
                        let text = try await studio.cove.write(prompt, modelID: studio.languageModel)
                        try Task.checkCancellation()
                        guard hud.script == original else { return }
                        hud.script = String(text.prefix(12000))
                        hud.showScript = true
                    }
                }.disabled(
                    topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || studio.languageModel.isEmpty
                        || !studio.cove.connected)
            }
            TextEditor(text: $hud.script).font(.body).frame(height: 155)
                .padding(6).background(Color.card, in: .rect(cornerRadius: 9)).accessibilityLabel(L("Script"))
                .onChange(of: hud.script) { _, text in
                    if text.count > 12000 { hud.script = String(text.prefix(12000)) }
                    if !text.isEmpty { hud.showScript = true }
                }
            HStack {
                Text(localizedFormat("%d words/min", Int(hud.wordsPerMinute))).monospacedDigit()
                Slider(value: $hud.wordsPerMinute, in: 70...240, step: 5).accessibilityLabel(L("Reading pace"))
            }
            Toggle(L("Adapt pace to microphone activity"), isOn: $hud.followSpeech).disabled(!studio.microphone)
            Text(
                L(
                    "With no microphone the script scrolls at a fixed speed. The floating panel stays out of the recording."
                )
            )
            .font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
        }.frame(width: 425).padding(20)
    }
}
