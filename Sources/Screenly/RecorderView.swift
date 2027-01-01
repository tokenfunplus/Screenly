import ScreenlyCore
import SwiftUI

extension CaptureKind {
    var label: String {
        switch self {
        case .display: L("Display")
        case .window: L("Window")
        case .region: L("Area")
        }
    }
    var symbol: String {
        switch self {
        case .display: "display"
        case .window: "macwindow"
        case .region: "rectangle.dashed"
        }
    }
}

struct RecorderView: View {
    @ObservedObject var studio: Studio
    @State private var options = false

    var body: some View {
        VStack(spacing: 32) {
            HStack(spacing: 44) {
                VStack(alignment: .leading, spacing: 16) {
                    Group {
                        if let selected = studio.selection {
                            SourceStill(
                                recorder: studio.recorder, source: selected,
                                cleanDesktop: studio.captureOptions.cleanDesktop
                            ).id(selected.id + String(studio.captureOptions.cleanDesktop))
                        } else {
                            RecorderArtwork(mode: studio.mode)
                        }
                    }.aspectRatio(1.41, contentMode: .fit)
                    HStack(spacing: 7) {
                        Image(systemName: "arrow.down.doc")
                        Text(L("Drop a movie here to edit"))
                        Spacer()
                        if let url = studio.recent {
                            Button {
                                studio.open(url)
                            } label: {
                                Label(L("Resume last edit"), systemImage: "clock.arrow.circlepath")
                            }.buttonStyle(.plain).foregroundStyle(Color.lavender).help(url.lastPathComponent)
                        }
                    }
                    .font(.system(size: 13, weight: .medium)).foregroundStyle(Color.muted)
                }
                .frame(maxWidth: 590)
                controls.frame(width: 326)
            }
            .padding(.horizontal, 42)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RadialGradient(
                colors: [Color.highlight.opacity(0.085), .clear],
                center: UnitPoint(x: 0.27, y: 0.46), startRadius: 10, endRadius: 460))
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Text(L("New recording")).font(.system(size: 26, weight: .semibold))
                Spacer()
                Button {
                    options.toggle()
                } label: {
                    Image(systemName: "slider.horizontal.3").font(.title3).frame(width: 36, height: 32)
                }
                .buttonStyle(.plain).accessibilityLabel(L("Recording options")).help(L("Recording options"))
                .popover(isPresented: $options, arrowEdge: .trailing) { RecordingPreferences(studio: studio) }
            }
            HStack(spacing: 8) {
                ForEach(CaptureKind.allCases, id: \.rawValue) { mode in
                    let selected = studio.mode == mode
                    Button {
                        if studio.mode != mode {
                            studio.selection = nil
                            studio.mode = mode
                        }
                    } label: {
                        VStack(spacing: 9) {
                            Image(systemName: mode.symbol).font(.system(size: 20, weight: .medium))
                                .frame(height: 23)
                            Text(mode.label).font(.system(size: 13, weight: .medium))
                        }
                        .frame(maxWidth: .infinity, minHeight: 78)
                        .foregroundStyle(selected ? Color.lavender : Color.muted)
                        .background(selected ? Color.highlight.opacity(0.16) : Color.card, in: .rect(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(selected ? Color.highlight : .hairline, lineWidth: selected ? 1.5 : 1)
                        )
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Button {
                studio.chooseSource()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: studio.mode.symbol).foregroundStyle(Color.muted)
                    if let selection = studio.selection {
                        Text(selection.name).lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 4)
                        Text(studio.captureOptions.resolution.sizeLabel(selection)).font(.caption.monospacedDigit())
                            .foregroundStyle(Color.muted)
                    } else {
                        Text(
                            studio.mode == .region
                                ? L("Select an area")
                                : (studio.mode == .display ? L("Choose a display") : L("Choose a window")))
                        Spacer()
                    }
                    Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(Color.muted)
                }
                .padding(.horizontal, 14).frame(height: 44)
                .background(Color.card, in: .rect(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.hairline))
                .contentShape(Rectangle())
            }.buttonStyle(.plain)
            VStack(spacing: 12) {
                option(L("Camera"), icon: "video", enabled: $studio.captureOptions.camera)
                    .help(L("Save a separate camera movie for picture in picture."))
                option(L("Microphone"), icon: "mic", enabled: $studio.microphone)
                option(L("System audio"), icon: "speaker.wave.2", enabled: $studio.systemAudio)
                    .help(L("System audio can include sounds outside the selected area."))
                option(L("Cursor effects"), icon: "cursorarrow.rays", enabled: $studio.pointerEffects)
                    .help(L("Keep cursor positions and clicks in the edit for zoom and highlights."))
            }.padding(.vertical, 3)
            Button {
                if studio.selection == nil { studio.chooseSource() } else { studio.record() }
            } label: {
                HStack {
                    Image(systemName: studio.selection == nil ? "viewfinder" : "record.circle")
                    Text(studio.selection == nil ? L("Select source") : L("Start recording"))
                }
            }.buttonStyle(CapsuleButton(fill: studio.selection == nil ? .highlight : .record, large: true))
            VStack(spacing: 10) {
                Button {
                    studio.showFolder()
                } label: {
                    Label(L("Movies / Screenly"), systemImage: "folder")
                }.buttonStyle(.plain).help(L("Show recordings in Finder"))
                Text(L("Menu bar timer · Click to stop, right-click for controls.")).font(.caption)
            }.foregroundStyle(Color.muted).frame(maxWidth: .infinity)
        }
    }

    private func option(_ label: String, icon: String, enabled: Binding<Bool>) -> some View {
        HStack(spacing: 11) {
            Image(systemName: icon).frame(width: 22).foregroundStyle(Color.muted)
            Text(label).font(.system(size: 14, weight: .medium))
            Spacer()
            Toggle(label, isOn: enabled).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
    }
}

extension RecordingResolution {
    func sizeLabel(_ source: CaptureSource) -> String {
        let size = size(for: source.pixelSize)
        return "\(Int(size.width)) × \(Int(size.height))"
    }
}

extension CaptureSource {
    var sizeLabel: String { "\(Int(pixelSize.width)) × \(Int(pixelSize.height))" }
}

private struct SourceStill: View {
    let recorder: ScreenRecorder
    let source: CaptureSource
    let cleanDesktop: Bool
    @State private var image: CGImage?
    @State private var loading = true
    @State private var refresh = 0

    var body: some View {
        GeometryReader { rect in
            ZStack {
                Color.black.opacity(0.35)
                if let image {
                    Image(decorative: image, scale: 1).resizable().aspectRatio(contentMode: .fit)
                        .frame(width: rect.size.width, height: rect.size.height)
                } else if !loading {
                    Label(L("Preview unavailable"), systemImage: "eye.slash").foregroundStyle(Color.muted)
                }
                if loading { ProgressView() }
            }
            .clipShape(.rect(cornerRadius: 19))
            .overlay(alignment: .bottomTrailing) {
                Button {
                    refresh += 1
                } label: {
                    Label(L("Refresh preview"), systemImage: "arrow.clockwise")
                }
                .buttonStyle(CapsuleButton(fill: .black.opacity(0.7)))
                .padding(12).disabled(loading)
            }
            .task(id: refresh) {
                loading = true
                let result = try? await recorder.preview(of: source, cleanDesktop: cleanDesktop)
                if !Task.isCancelled {
                    image = result
                    loading = false
                }
            }
        }
    }
}

/// A static illustration, never a live preview of the user's desktop.
private struct RecorderArtwork: View {
    let mode: CaptureKind

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            ZStack {
                LinearGradient(
                    colors: [Color(rgb: 0x1A1659), Color(rgb: 0x6240DF), Color(rgb: 0xC787ED)],
                    startPoint: .topLeading, endPoint: .bottomTrailing)
                Canvas { context, size in
                    for i in 0..<7 {
                        let v = Double(i) / 6
                        var wave = Path()
                        wave.move(to: .init(x: -4, y: height * (0.18 + v * 0.7)))
                        wave.addCurve(
                            to: .init(x: width + 4, y: height * (0.10 + v * 0.65)),
                            control1: .init(x: width * (0.38 + v * 0.5), y: height * (-0.32 + v * 0.8)),
                            control2: .init(x: width * (0.39 + v * 0.07), y: height * (1.1 + 0.2 * v)))
                        wave.addLine(to: .init(x: width + 4, y: height + 4))
                        wave.addLine(to: .init(x: -4, y: height + 4))
                        wave.closeSubpath()
                        let colors: [Color] = [
                            Color(hue: 0.59 + v * 0.08, saturation: 0.55 + v * 0.24, brightness: 1 - v * 0.55),
                            Color(hue: 0.73 - v * 0.07, saturation: 0.54 + v * 0.23, brightness: 1 - v * 0.65),
                            Color(hue: 0.91 - v * 0.19, saturation: 0.34 + v * 0.55, brightness: 1 - v * 0.58),
                        ]
                        context.fill(
                            wave,
                            with: .linearGradient(
                                Gradient(colors: colors),
                                startPoint: .init(x: 0, y: height * 0.65), endPoint: .init(x: width, y: height * 0.36)))
                        context.stroke(wave, with: .color(.white.opacity(0.2)), lineWidth: 1)
                    }
                }
                let w = width * (mode == .region ? 0.46 : 0.62)
                let h = height * (mode == .region ? 0.42 : 0.57)
                RoundedRectangle(cornerRadius: 14)
                    .fill(.black.opacity(0.18))
                    .frame(width: w, height: h)
                    .overlay {
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(
                                .white.opacity(0.85),
                                style: StrokeStyle(lineWidth: 1.6, dash: mode == .region ? [6, 5] : []))
                        if mode == .window {
                            HStack(spacing: 5) {
                                ForEach(0..<3, id: \.self) { _ in Circle().fill(.white.opacity(0.8)).frame(width: 6) }
                                Spacer()
                            }.padding(13).frame(maxHeight: .infinity, alignment: .top)
                        }
                        ForEach(0..<4, id: \.self) { index in
                            RoundedRectangle(cornerRadius: 3).fill(.white)
                                .frame(width: 11, height: 11).shadow(color: .black.opacity(0.22), radius: 3)
                                .offset(
                                    x: (index % 2 == 0 ? -1 : 1) * (w / 2 - 3),
                                    y: (index < 2 ? -1 : 1) * (h / 2 - 3))
                        }
                    }
                Circle().fill(.ultraThinMaterial).frame(width: width * 0.165, height: width * 0.165)
                    .overlay(Circle().strokeBorder(.white.opacity(0.55), lineWidth: 1.5))
                    .overlay(Circle().fill(.white).padding(width * 0.046))
                    .shadow(color: .black.opacity(0.2), radius: 16, y: 12)
                Image(systemName: "cursorarrow")
                    .font(.system(size: width * 0.098, weight: .bold))
                    .shadow(color: .black.opacity(0.4), radius: 5, y: 5)
                    .offset(x: width * 0.093, y: width * 0.091)
            }
            .clipShape(.rect(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Color.white.opacity(0.16)))
            .animation(.easeInOut(duration: 0.2), value: mode)
        }.accessibilityHidden(true)
    }
}
