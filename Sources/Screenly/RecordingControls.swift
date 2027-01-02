import ScreenlyCore
import SwiftUI

struct RecordingControls: View {
    @ObservedObject var studio: Studio
    var body: some View {
        VStack(spacing: 21) {
            if studio.recordingActive {
                let paused = studio.phase == .paused
                Label(paused ? L("Paused") : L("Recording"), systemImage: paused ? "pause.fill" : "record.circle.fill")
                    .foregroundStyle(paused ? .orange : Color.record)
                TimelineView(.periodic(from: .now, by: 0.12)) { _ in
                    VStack(spacing: 12) {
                        Text(clockText(studio.recording?.time ?? 0))
                            .font(.system(size: 58, weight: .medium, design: .rounded)).monospacedDigit()
                        if studio.microphone {
                            HStack {
                                Image(systemName: "mic.fill")
                                ProgressView(value: studio.recording?.meter ?? 0)
                                    .accessibilityLabel(L("Microphone level")).tint(.mint).frame(width: 180)
                            }
                        }
                        Text(localizedFormat("%d markers", studio.recording?.markerCount ?? 0))
                            .font(.callout).foregroundStyle(Color.muted)
                    }
                }
                Text(studio.selection?.name ?? L("Recording")).foregroundStyle(.secondary).lineLimit(1)
                HStack {
                    Button {
                        studio.togglePause()
                    } label: {
                        Label(paused ? L("Resume") : L("Pause"), systemImage: paused ? "play.fill" : "pause.fill")
                    }
                    Button {
                        studio.addMarker()
                    } label: {
                        Label(L("Add marker"), systemImage: "flag")
                    }.disabled(paused)
                    Menu {
                        ForEach(CaptureDrawing.Kind.allCases, id: \.self) { tool in
                            Button {
                                studio.annotate(tool)
                            } label: {
                                Label(tool.title, systemImage: tool.symbol)
                            }
                        }
                    } label: {
                        Label(L("Annotate"), systemImage: "pencil.tip")
                    }.fixedSize().disabled(paused)
                    Button {
                        studio.togglePause(retake: true)
                    } label: {
                        Label(L("Retake segment"), systemImage: "arrow.counterclockwise")
                    }.help(L("Record a replacement for the last take. The original stays in your movie."))
                    Button {
                        studio.stopRecording()
                    } label: {
                        Label(L("Stop recording"), systemImage: "stop.fill")
                    }.buttonStyle(CapsuleButton(fill: .record))
                }.buttonStyle(CapsuleButton())
                Text(L("Annotations appear in edits and exports. They do not hide content in the original."))
                    .foregroundStyle(Color.muted).font(.caption)
                HStack {
                    Button(L("Floating controls")) {
                        studio.recordingHUD.floating = true
                        studio.recordingHUD.present(studio: studio)
                    }
                    Button(L("Hide controls")) { studio.window?.orderOut(nil) }
                }.buttonStyle(CapsuleButton())
            } else if studio.countdownLeft > 0 {
                Text("\(studio.countdownLeft)").font(.system(size: 94, weight: .bold, design: .rounded))
                Text(L("Get ready")).foregroundStyle(.secondary)
                Button(L("Cancel")) { studio.cancelCountIn() }.keyboardShortcut(.cancelAction)
            } else {
                ProgressView()
                Text(
                    studio.phase == .preparing
                        ? L("Starting recording…")
                        : studio.phase == .pausing ? L("Pausing…") : L("Finishing recording…"))
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct RecordingPreferences: View {
    @ObservedObject var studio: Studio
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(L("Recording options")).font(.title3.bold())
                Spacer()
                Button(L("Done")) { dismiss() }.keyboardShortcut(.defaultAction)
            }
            HStack {
                Picker(L("Quality"), selection: $studio.captureOptions.resolution) {
                    Text("720p").tag(RecordingResolution.hd)
                    Text("1080p").tag(RecordingResolution.fullHD)
                    Text("1440p").tag(RecordingResolution.quadHD)
                    Text(L("Retina · up to 4K")).tag(RecordingResolution.retina)
                }
                Picker(L("Frame rate"), selection: $studio.captureOptions.fps) {
                    Text("30 fps").tag(30)
                    Text("60 fps").tag(60)
                }
            }
            Text(L("Resolution is capped by the source. Microphone and system audio use separate tracks."))
                .font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            Toggle(L("3-second countdown"), isOn: $studio.countdown)
            Toggle(L("Hide desktop icons and notification banners"), isOn: $studio.captureOptions.cleanDesktop)
                .disabled(studio.mode == .window)
            Text(
                L(
                    "Filters Finder desktop layers and Notification Center in display and area captures. Check the preview."
                )
            )
            .font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            Toggle(L("Follow typing focus"), isOn: $studio.captureOptions.inputFocus)
            Toggle(L("Show Command shortcuts in the video"), isOn: $studio.captureOptions.showShortcuts)
            Text(
                L(
                    "Accessibility enables these two features. Store only input positions and supported shortcuts, never typed text."
                )
            )
            .font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            Divider()
            Toggle(L("Global shortcuts"), isOn: $studio.globalKeys)
                .onChange(of: studio.globalKeys) { _, _ in studio.updateRecordingShortcuts() }
            if studio.globalKeys {
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 7) {
                    ForEach(Array(RecordingAction.allCases.enumerated()), id: \.offset) { index, action in
                        GridRow {
                            Text(action.title)
                            Text("⌃ ⇧ ⌘").foregroundStyle(Color.muted)
                            Picker(action.title, selection: $studio.recordingKeys[index]) {
                                ForEach(RecordingAction.letters, id: \.0) { pair in
                                    Text(pair.0).tag(pair.0).disabled(
                                        studio.recordingKeys.contains(pair.0) && pair.0 != studio.recordingKeys[index])
                                }
                            }.labelsHidden().frame(width: 76)
                        }
                    }
                }
                .onChange(of: studio.recordingKeys) { _, _ in studio.updateRecordingShortcuts() }
            }
        }
        .toggleStyle(.switch).controlSize(.small).padding(20).frame(width: 434)
    }
}
