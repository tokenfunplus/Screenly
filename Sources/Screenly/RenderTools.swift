import AppKit
import ScreenlyCore
import SwiftUI
import UniformTypeIdentifiers

struct RenderTools: View {
    @ObservedObject var editor: Editor
    var brandOnly = false
    @AppStorage("screenly.style.templates.v1") private var templateData = Data()
    @State private var templateName = ""
    @State private var focus = CGPoint(x: 0.5, y: 0.5)
    @State private var manualZoom = 1.6
    @State private var speed = 2.0

    private var style: VideoStyle { editor.project.edit.style }
    private var keys: [ZoomKeyframe] { editor.project.edit.keyframes ?? [] }
    private var templates: [String: VideoStyle] {
        (try? JSONDecoder().decode([String: VideoStyle].self, from: templateData)) ?? [:]
    }

    private func setting<T>(_ key: WritableKeyPath<VideoStyle, T?>, _ fallback: T) -> Binding<T> {
        Binding(get: { style[keyPath: key] ?? fallback }, set: { editor.project.edit.style[keyPath: key] = $0 })
    }

    private func sound<T>(_ key: WritableKeyPath<SoundSettings, T>) -> Binding<T> {
        Binding(
            get: { (editor.project.edit.audio ?? SoundSettings())[keyPath: key] },
            set: { value in
                var options = editor.project.edit.audio ?? SoundSettings()
                options[keyPath: key] = value
                editor.project.edit.audio = options
            })
    }

    private func row(_ title: String, value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(L(title))
                Spacer()
                Text(value.wrappedValue, format: .percent.precision(.fractionLength(0...1))).monospacedDigit()
                    .foregroundStyle(Color.muted)
            }
            Slider(value: value, in: range).accessibilityLabel(L(title))
        }
    }

    private func options<T: RawRepresentable & CaseIterable & Hashable>(
        _ title: String, _ value: Binding<T>
    ) -> some View where T.RawValue == String {
        Picker(L(title), selection: value) {
            ForEach(Array(T.allCases), id: \.self) { choice in
                Text(L(choice.rawValue)).tag(choice)
            }
        }
    }

    private func group<Content: View>(_ title: String, icon: String, @ViewBuilder content: @escaping () -> Content)
        -> some View
    {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 13) { content() }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12)
        } label: {
            Label(L(title), systemImage: icon).font(.headline)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            if brandOnly {
                Label(L("Opening and closing titles"), systemImage: "rectangle.inset.filled.and.person.filled").font(
                    .headline)
                TextField(L("Opening title"), text: setting(\.openingTitle, "")).textFieldStyle(.roundedBorder)
                TextField(L("Closing title"), text: setting(\.closingTitle, "")).textFieldStyle(.roundedBorder)
                Text(L("Titles fade over the first and last shots. Save the full style to reuse it.")).foregroundStyle(
                    Color.muted)
                if editor.project.guide != nil {
                    Toggle(
                        L("Brand guide screenshots"),
                        isOn: Binding(
                            get: { editor.project.guide?.useBrand == true },
                            set: { editor.project.guide?.useBrand = $0 }))
                }
                Divider()
                HStack {
                    ForEach(Backdrop.allCases, id: \.self) { choice in
                        Button {
                            editor.project.edit.style.backdrop = choice
                            editor.project.edit.style.wallpaper = nil
                        } label: {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(
                                    LinearGradient(
                                        colors: choice.colors.map(Color.init(rgb:)), startPoint: .topLeading,
                                        endPoint: .bottomTrailing)
                                )
                                .frame(height: 30)
                                .overlay {
                                    if style.backdrop == choice {
                                        Image(systemName: "checkmark").foregroundStyle(.white)
                                    }
                                }
                        }.buttonStyle(.plain).accessibilityLabel(L(choice.rawValue.capitalized))
                    }
                }
                artwork
                options("Typeface", setting(\.captionFace, .sans))
                options("Highlight color", setting(\.pointerColor, .gold))
                Divider()
                presets
            } else {
                Divider()
                options("Canvas", setting(\.aspect, .source))
                group("Camera movement", icon: "viewfinder") { zoom }
                Divider()
                group("Playback speed", icon: "speedometer") { playback }
                Divider()
                group("Privacy masks", icon: "eye.slash") { PrivacyTools(editor: editor) }
                Divider()
                group("Frame and branding", icon: "photo") { artwork }
                Divider()
                group("Subtitle appearance", icon: "captions.bubble") { subtitles }
                if editor.project.edit.capture?.camera != nil {
                    Divider()
                    group("Camera overlay", icon: "person.crop.circle") { camera }
                }
                Divider()
                group("Audio mix", icon: "waveform") { audio }
                Divider()
                group("Style templates", icon: "square.stack") { presets }
            }
        }.toggleStyle(.switch).controlSize(.small)
    }

    @ViewBuilder private var zoom: some View {
        options("Motion preset", setting(\.preset, .natural))
        options("Easing", setting(\.curve, .smooth))
        row("Camera speed", value: setting(\.cameraSpeed, 1), 0.4...2.5)
        options("Highlight color", setting(\.pointerColor, .gold))
        row("Highlight size", value: setting(\.pointerScale, 1), 0.5...2)
        if editor.edit.capture?.shortcuts.isEmpty == false {
            Toggle(L("Shortcut badges"), isOn: setting(\.showShortcuts, true))
        }
        Divider()
        Text(L("Choose a zoom target on the frame map.")).font(.callout).foregroundStyle(Color.muted)
        GeometryReader { geometry in
            let size = geometry.size
            ZStack {
                RoundedRectangle(cornerRadius: 8).fill(Color.highlight.opacity(0.14))
                Rectangle().strokeBorder(Color.lavender.opacity(0.75), lineWidth: 1)
                    .frame(width: size.width / manualZoom, height: size.height / manualZoom)
                    .position(
                        x: size.width * (0.5 / manualZoom + (1 - 1 / manualZoom) * focus.x),
                        y: size.height * (0.5 / manualZoom + (1 - 1 / manualZoom) * focus.y))
                Image(systemName: "scope").foregroundStyle(Color.lavender)
                    .position(x: size.width * focus.x, y: size.height * focus.y)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { drag in
                    focus.x = max(0, min(1, drag.location.x / max(1, size.width)))
                    focus.y = max(0, min(1, drag.location.y / max(1, size.height)))
                })
        }.frame(height: 116)
        HStack {
            Text("X")
            Slider(value: $focus.x, in: 0...1).accessibilityLabel(L("Horizontal focus"))
            Text("Y")
            Slider(value: $focus.y, in: 0...1).accessibilityLabel(L("Vertical focus"))
        }
        row("Keyframe zoom", value: $manualZoom, 1...4)
        Button {
            let time = editor.edit.sourceTime(at: editor.time)
            var frames = keys.filter { abs($0.time - time) > 0.05 }
            frames.append(ZoomKeyframe(time: time, x: focus.x, y: focus.y, zoom: manualZoom))
            editor.project.edit.keyframes = frames.sorted { $0.time < $1.time }
        } label: {
            Label(L("Set keyframe"), systemImage: "diamond.fill")
        }.buttonStyle(CapsuleButton())
        ForEach(keys.indices, id: \.self) { index in
            let key = keys[index]
            HStack {
                Button(clockText(key.time)) {
                    editor.pause()
                    editor.seek(editor.edit.outputTime(at: key.time))
                    focus = CGPoint(x: key.x, y: key.y)
                    manualZoom = key.zoom
                }.buttonStyle(.plain).monospacedDigit().foregroundStyle(Color.lavender)
                Spacer()
                Text(String(format: "%.2f×", key.zoom)).monospacedDigit()
                Button {
                    guard keys.indices.contains(index) else { return }
                    editor.project.edit.keyframes?.remove(at: index)
                } label: {
                    Image(systemName: "trash").accessibilityLabel(L("Delete keyframe"))
                }.buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder private var playback: some View {
        let speeds = editor.project.edit.speeds ?? []
        Picker(L("Speed"), selection: $speed) {
            ForEach([0.25, 0.5, 0.75, 1, 1.25, 1.5, 2, 3, 4, 6, 8], id: \.self) { rate in
                Text(verbatim: String(format: "%g×", rate)).tag(rate)
            }
        }
        let range = editor.selection ?? .init(start: editor.project.start, end: editor.project.end)
        Button(editor.selection != nil ? L("Set selection speed") : L("Set full trim speed")) {
            var updated: [SpeedRange] = []
            for item in speeds {
                if item.end <= range.start || item.start >= range.end {
                    updated.append(item)
                } else {
                    if item.start < range.start {
                        updated.append(.init(start: item.start, end: range.start, rate: item.rate))
                    }
                    if item.end > range.end { updated.append(.init(start: range.end, end: item.end, rate: item.rate)) }
                }
            }
            if speed != 1 { updated.append(.init(start: range.start, end: range.end, rate: speed)) }
            editor.project.edit.speeds = updated.sorted { $0.start < $1.start }
        }.buttonStyle(CapsuleButton())
        if !speeds.isEmpty {
            ForEach(speeds.indices, id: \.self) { index in
                let range = speeds[index]
                HStack {
                    Button(clockText(range.start) + " – " + clockText(range.end)) {
                        editor.pause()
                        editor.seek(editor.edit.outputTime(at: range.start))
                    }.buttonStyle(.plain).foregroundStyle(Color.lavender)
                    Spacer()
                    Text(verbatim: String(format: "%g×", range.rate)).monospacedDigit()
                    Button {
                        guard speeds.indices.contains(index) else { return }
                        editor.project.edit.speeds?.remove(at: index)
                    } label: {
                        Image(systemName: "trash").accessibilityLabel(L("Remove speed change"))
                    }.buttonStyle(.plain)
                }
            }
            Button(L("Reset all speeds")) { editor.project.edit.speeds = nil }
        }
    }

    @ViewBuilder private var subtitles: some View {
        options("Typeface", setting(\.captionFace, .sans))
        row("Text size", value: setting(\.captionScale, 1), 0.6...1.7)
        row("Subtitle background", value: setting(\.captionPlate, 0.84), 0...1)
        Toggle(L("Text outline"), isOn: setting(\.captionOutline, false))
        Toggle(L("Fade captions"), isOn: setting(\.animateCaptions, false))
    }

    @ViewBuilder private var artwork: some View {
        row("Corner radius", value: setting(\.cornerRadius, 0.018), 0...0.09)
        row("Window border", value: setting(\.border, 0), 0...0.012)
        row("Shadow", value: setting(\.shadowStrength, 0.58), 0...1)
        imagePicker("Background image", \.wallpaper)
        imagePicker("Logo", \.watermark)
        TextField(L("Watermark text"), text: setting(\.brand, "")).textFieldStyle(.roundedBorder)
    }

    private func imagePicker(_ label: String, _ key: WritableKeyPath<VideoStyle, URL?>) -> some View {
        HStack {
            Button(L(label)) {
                let picker = NSOpenPanel()
                picker.allowedContentTypes = [.png, .jpeg, .heic, .tiff, .webP]
                picker.allowsMultipleSelection = false
                if picker.runModal() == .OK, let url = picker.url {
                    editor.project.edit.style[keyPath: key] = url
                }
            }
            if let url = style[keyPath: key] {
                Text(verbatim: url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                Button {
                    editor.project.edit.style[keyPath: key] = nil
                } label: {
                    Image(systemName: "xmark.circle").accessibilityLabel(L("Remove image"))
                }.buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder private var camera: some View {
        Toggle(L("Show camera"), isOn: setting(\.showCamera, true))
        options("Position", setting(\.cameraCorner, .bottomRight))
        options("Portrait effect", setting(\.cameraEffect, .plain))
        Toggle(L("Circular frame"), isOn: setting(\.cameraCircle, true))
        row("Camera size", value: setting(\.cameraSize, 0.30), 0.12...0.62)
        if style.cameraEffect != nil && style.cameraEffect != .plain {
            Text(L("Review the edges of the camera image before sharing.")).foregroundStyle(Color.muted)
        }
    }

    @ViewBuilder private var audio: some View {
        row("Original track", value: sound(\.level), 0...1)
        row("Second track", value: sound(\.secondary), 0...1)
        if editor.edit.voiceovers?.isEmpty == false {
            row("Narration", value: sound(\.narration), 0...1)
            row("Original under narration", value: sound(\.underVoice), 0...1)
        }
        Toggle(L("Reduce background noise"), isOn: sound(\.denoise))
        Toggle(L("Reduce room reflections"), isOn: sound(\.reduceEcho))
        Toggle(L("Balance speech levels"), isOn: sound(\.levelSpeech))
        Text(L("Speech processing affects the original audio in playback and export."))
            .font(.caption).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
    }

    private func storeTemplate(_ name: String, value: VideoStyle?) {
        var table = templates
        table[name] = value
        if let data = try? JSONEncoder().encode(table) { templateData = data }
        templateName = ""
    }

    @ViewBuilder private var presets: some View {
        HStack {
            TextField(L("Template name"), text: $templateName).textFieldStyle(.roundedBorder)
            let name = templateName.trimmingCharacters(in: .whitespacesAndNewlines)
            Button(L("Save style")) { storeTemplate(name, value: style) }
                .disabled(name.isEmpty || templates[name] != nil)
        }
        ForEach(templates.keys.sorted(), id: \.self) { name in
            HStack {
                Button {
                    if let selected = templates[name] { editor.project.edit.style = selected }
                } label: {
                    Text(verbatim: name).lineLimit(1).foregroundStyle(Color.lavender)
                }.buttonStyle(.plain)
                Spacer()
                Button {
                    storeTemplate(name, value: nil)
                } label: {
                    Image(systemName: "trash").accessibilityLabel(L("Delete template"))
                }.buttonStyle(.plain)
            }
        }
        Button(L("Reset appearance")) { editor.project.edit.style = VideoStyle() }
    }
}
