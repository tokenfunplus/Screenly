import AVFoundation
import ScreenlyCore
import SwiftUI

struct Timeline: View {
    @ObservedObject var editor: Editor
    @State private var zoom = 1.0
    @State private var selecting = false
    @State private var offset = 0.0
    @State private var scrolling = ScrollPosition(x: 0)
    @State private var movingCaption: Int?
    @State private var captionStart = false
    @State private var draggingCaption = false
    @State private var movingZoom: Int?
    @State private var draggingZoom = false
    private let space = "source timeline"

    var body: some View {
        VStack(spacing: 6) {
            tools
            HStack(spacing: 6) {
                VStack(spacing: 0) {
                    Color.clear.frame(height: 21)
                    laneLabel("film", "Video", 32)
                    laneLabel("waveform", "Audio", 27)
                    laneLabel("captions.bubble", "Captions", 19)
                    laneLabel("viewfinder", "Zoom and markers", 15)
                    if hasCamera { laneLabel("video", "Camera", 15) }
                }.frame(width: 18)
                GeometryReader { proxy in
                    let viewport = proxy.size.width
                    let width = max(1, viewport * zoom)
                    let scale = width / max(0.001, editor.edit.duration)
                    let x = editor.sourceTime * scale
                    ScrollView(.horizontal) {
                        tracks(width: width, scale: scale, position: x)
                    }
                    .scrollPosition($scrolling)
                    .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.x }) { _, value in offset = value
                    }
                    .onChange(of: x) { _, next in
                        if editor.playing && (next < offset || next > offset + viewport - 5) {
                            scrolling.scrollTo(x: min(width - viewport, max(0, next - viewport / 5)))
                        }
                    }
                    .onChange(of: zoom) { _, _ in
                        scrolling.scrollTo(x: min(width - viewport, max(0, x - viewport / 2)))
                    }
                }
            }.frame(height: trackHeight)
        }
        .padding(.horizontal, 16).padding(.bottom, 10)
        .onChange(of: editor.file) { _, _ in
            zoom = 1
            selecting = false
            movingCaption = nil
        }
    }

    private var hasCamera: Bool { editor.edit.capture?.camera != nil }
    private var trackHeight: Double { hasCamera ? 129 : 114 }

    private func laneLabel(_ symbol: String, _ title: String, _ height: CGFloat) -> some View {
        Image(systemName: symbol).font(.caption).foregroundStyle(Color.muted)
            .frame(height: height).help(L(title)).accessibilityLabel(L(title))
    }

    private func icon(_ symbol: String, _ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 23, height: 25)
                .contentShape(Rectangle())
        }.buttonStyle(.plain).help(L(title)).accessibilityLabel(L(title))
    }

    private var tools: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 3) {
                editTools
                Spacer(minLength: 4)
                zoomTools
            }
            VStack(spacing: 1) {
                HStack(spacing: 3) {
                    editTools
                    Spacer(minLength: 0)
                }
                HStack(spacing: 3) {
                    Spacer()
                    zoomTools
                }
            }
        }.font(.system(size: 12, weight: .medium))
    }

    @ViewBuilder private var editTools: some View {
        icon("arrow.uturn.backward", "Undo", editor.undo)
            .keyboardShortcut("z").disabled(!editor.canUndo)
        icon("arrow.uturn.forward", "Redo", editor.redo)
            .keyboardShortcut("z", modifiers: [.command, .shift]).disabled(!editor.canRedo)
        history
        Divider().frame(height: 16).padding(.horizontal, 3)
        icon("scissors", "Split at playhead", editor.split).keyboardShortcut("b")
        icon("rectangle.dashed", "Drag to select a source range") {
            selecting.toggle()
            if !selecting { editor.selection = nil }
        }
        .foregroundStyle(selecting ? Color.lavender : .primary)
        .background(selecting ? Color.highlight.opacity(0.25) : .clear, in: .rect(cornerRadius: 6))
        icon("selection.pin.in.out", "Select segment at playhead") {
            editor.selection = editor.segment(at: editor.sourceTime)
        }
        icon(
            editor.copying ? "hourglass" : editor.copied ? "checkmark" : "doc.on.doc",
            "Copy selection as an MP4 file", editor.copySelection
        )
        .disabled(editor.selection == nil || editor.copying)
        icon("trash", "Cut selected range", editor.deleteSelection)
            .keyboardShortcut(.delete, modifiers: .command).disabled(editor.selection == nil)
        icon("arrow.uturn.left.circle", "Restore manual cuts in selection", editor.restoreSelection)
            .disabled(editor.selection == nil || editor.project.manualRanges.isEmpty)
        cutMenu
    }

    @ViewBuilder private var zoomTools: some View {
        if let range = editor.selection {
            Text(String(format: "%.2f s", range.duration))
                .lineLimit(1).font(.caption.monospacedDigit()).foregroundStyle(Color.lavender)
        }
        icon("minus.magnifyingglass", "Zoom out") { zoom = max(1, zoom / 2) }
            .disabled(zoom == 1)
        Button {
            zoom = 1
        } label: {
            Text("\(Int(zoom))×").monospacedDigit().frame(minWidth: 22)
        }.buttonStyle(.plain).help(L("Fit timeline"))
        icon("plus.magnifyingglass", "Zoom in") { zoom = min(16, zoom * 2) }
            .disabled(zoom == 16)
        icon("arrow.up.left.and.arrow.down.right", "Full screen preview", editor.previewFullScreen)
            .keyboardShortcut("f", modifiers: [.command, .shift]).disabled(editor.preparing)

    }

    private var history: some View {
        Menu {
            Button(L("Save version")) { editor.saveVersion() }
            if !editor.versions.isEmpty {
                Divider()
                Section(L("Restore version")) {
                    ForEach(editor.versions) { item in
                        Button(item.modified.formatted(date: .abbreviated, time: .standard)) {
                            editor.restoreVersion(item)
                        }
                    }
                }
            }
        } label: {
            Label(L("Version history"), systemImage: "clock.arrow.circlepath").labelStyle(.iconOnly)
        }.menuStyle(.borderlessButton).fixedSize().help(L("Version history"))
    }

    private var cutMenu: some View {
        Menu {
            Button(L("Clear selection")) {
                editor.selection = nil
                selecting = false
            }
            .disabled(editor.selection == nil)
            Button(L("Clear splits")) { editor.project.splits = nil }
                .disabled((editor.project.splits ?? []).isEmpty)
            Button(L("Restore all manual cuts")) { editor.project.manualCuts = nil }
                .disabled(editor.project.manualRanges.isEmpty)
            if let markers = editor.edit.capture?.markers, !markers.isEmpty {
                Section(L("Recording markers")) {
                    ForEach(Array(markers.enumerated()), id: \.offset) { _, point in
                        Button(clockText(point)) { editor.seek(editor.edit.outputTime(at: point)) }
                    }
                }
            }
            if !editor.project.manualRanges.isEmpty {
                Section(L("Restore range")) {
                    ForEach(Array(editor.project.manualRanges.enumerated()), id: \.offset) { _, range in
                        Button(clockText(range.start) + " – " + clockText(range.end)) {
                            editor.project.restoreRange(range)
                        }
                    }
                }
            }
        } label: {
            Label(L("Range options"), systemImage: "ellipsis.circle").labelStyle(.iconOnly)
        }.menuStyle(.borderlessButton).fixedSize().help(L("Range options"))
    }

    private func tracks(width: Double, scale: Double, position: Double) -> some View {
        ZStack(alignment: .topLeading) {
            filmstrip(width: width).offset(y: 21)
            Canvas { context, size in
                drawTracks(context: &context, size: size, scale: scale)
            }
            .contentShape(Rectangle())
            .gesture(trackGesture(scale: scale))
            .accessibilityLabel(L("Source timeline"))
            .accessibilityValue(clockText(editor.sourceTime))
            .accessibilityAdjustableAction {
                editor.seek(editor.time + ($0 == .increment ? 1 : -1))
            }
            Rectangle().fill(Color.primary).frame(width: 2, height: trackHeight - 13)
                .offset(x: position - 1, y: 15).allowsHitTesting(false)
            handle(start: true, scale: scale)
            handle(start: false, scale: scale)
        }.frame(width: width, height: trackHeight)
            .coordinateSpace(name: space)
            .clipped()
    }

    private func filmstrip(width: Double) -> some View {
        let count = min(96, max(1, Int(width / 58)))
        let size = width / Double(count)
        return LazyHStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { index in
                MovieStill(
                    url: editor.edit.source,
                    seconds: editor.edit.duration * (Double(index) + 0.5) / Double(count), width: 132
                )
                .frame(width: size, height: 32)
            }
        }.frame(height: 32).allowsHitTesting(false)
    }

    private func trackGesture(scale: Double) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(space))
            .onChanged { event in
                editor.pause()
                let duration = editor.edit.duration
                let source = min(duration, max(0, event.location.x / scale))
                let origin = min(duration, max(0, event.startLocation.x / scale))
                if selecting {
                    editor.selection = .init(start: min(origin, source), end: max(origin, source))
                } else if !draggingZoom && (99...114).contains(event.startLocation.y) {
                    draggingZoom = true
                    movingZoom = editor.project.edit.keyframes?.firstIndex {
                        abs(($0.time - origin) * scale) < 7
                    }
                } else if !draggingCaption && (80..<99).contains(event.startLocation.y) {
                    draggingCaption = true
                    let cues = editor.project.edit.captions
                    if let index = cues.firstIndex(where: { $0.start <= origin && origin <= $0.end }) {
                        let cue = cues[index]
                        let padding = min(8 / scale, (cue.end - cue.start) / 3)
                        if origin - cue.start <= padding || cue.end - origin <= padding {
                            movingCaption = index
                            captionStart = origin - cue.start <= padding
                        }
                    }
                }
                if let index = movingZoom, var points = editor.project.edit.keyframes,
                    points.indices.contains(index), abs(event.translation.width) >= 2
                {
                    let lower = index > 0 ? points[index - 1].time + 0.01 : 0
                    let upper = index + 1 < points.count ? points[index + 1].time - 0.01 : duration
                    if lower < upper {
                        points[index].directed = nil
                        points[index].time = max(lower, min(upper, source))
                        editor.project.edit.keyframes = points
                    }
                }
                if let index = movingCaption, editor.project.edit.captions.indices.contains(index),
                    abs(event.translation.width) >= 2
                {
                    let cue = editor.project.edit.captions[index]
                    editor.project.retimeCaption(
                        at: index, start: captionStart ? source : cue.start,
                        end: captionStart ? cue.end : source)
                }
                editor.seek(editor.edit.outputTime(at: source), dragging: true)
            }
            .onEnded { event in
                movingCaption = nil
                draggingCaption = false
                movingZoom = nil
                draggingZoom = false
                let source = min(editor.edit.duration, max(0, event.location.x / scale))
                editor.seek(editor.edit.outputTime(at: source))
                if selecting, (editor.selection?.duration ?? 0) < 0.03 {
                    editor.selection = editor.segment(at: source)
                }
            }
    }

    private func drawTracks(context: inout GraphicsContext, size: CGSize, scale: Double) {
        let duration = editor.edit.duration
        let ticks = max(1, min(Int(duration), Int(size.width / 86)))
        for index in 0...ticks {
            let ratio = Double(index) / Double(ticks)
            let label = Text(clockText(index == ticks ? duration : (duration * ratio).rounded())).font(
                .caption.monospacedDigit()
            ).foregroundColor(.muted)
            context.draw(
                label, at: CGPoint(x: size.width * ratio, y: 7),
                anchor: index == 0 ? .leading : index == ticks ? .trailing : .center)
        }
        func block(_ start: Double, _ end: Double, _ y: Double, _ height: Double) -> Path {
            Path(CGRect(x: start * scale, y: y, width: max(1, (end - start) * scale), height: height))
        }
        context.fill(block(0, duration, 55, 23), with: .color(.highlight.opacity(0.24)))
        if let levels = editor.analysis?.waveform, !levels.isEmpty {
            for i in 0..<Int(size.width / 3) {
                let level = levels[min(levels.count - 1, Int(Double(i * 3) / size.width * Double(levels.count)))]
                let h = max(2, 21 * level)
                let bar = Path(CGRect(x: CGFloat(i * 3), y: 66.5 - h / 2, width: 2, height: h))
                context.fill(bar, with: .color(.lavender.opacity(0.85)))
            }
        }
        for voice in editor.edit.voiceovers ?? [] {
            context.fill(block(voice.start, voice.end, 55, 5), with: .color(.mint))
        }
        context.fill(block(0, duration, 80, 17), with: .color(.surface))
        for cue in editor.edit.captions {
            let rect = block(cue.start, cue.end, 80, 17).boundingRect.insetBy(dx: 0.5, dy: 0)
            guard rect.width > 0 else { continue }
            context.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(.cyan.opacity(0.33)))
            if rect.width > 34 {
                var clipped = context
                clipped.clip(to: Path(rect.insetBy(dx: 4, dy: 0)))
                let label = Text(verbatim: String(cue.text.prefix(96))).font(.caption2).foregroundColor(.white)
                clipped.draw(label, at: CGPoint(x: rect.minX + 4, y: rect.midY), anchor: .leading)
            }
        }
        context.fill(block(0, duration, 100, 12), with: .color(.surface))
        for speed in editor.edit.speeds ?? [] {
            context.fill(block(speed.start, speed.end, 100, 12), with: .color(.indigo.opacity(0.6)))
        }
        for click in editor.edit.clicks {
            context.fill(
                Path(ellipseIn: CGRect(x: click.time * scale - 2.5, y: 103, width: 5, height: 5)),
                with: .color(.mint))
        }
        for frame in editor.edit.keyframes ?? [] {
            let x = frame.time * scale
            var diamond = Path()
            diamond.addLines([
                CGPoint(x: x, y: 100), CGPoint(x: x + 6, y: 106),
                CGPoint(x: x, y: 112), CGPoint(x: x - 6, y: 106),
            ])
            diamond.closeSubpath()
            context.fill(diamond, with: .color(.lavender))
        }
        if hasCamera {
            context.fill(
                block(0, duration, 115, 12),
                with: .color(.orange.opacity(editor.edit.style.showCamera == false ? 0.1 : 0.5)))
        }
        for cut in editor.edit.cuts {
            context.fill(block(cut.start, cut.end, 21, trackHeight - 23), with: .color(Color.shell.opacity(0.84)))
        }
        for range in editor.project.manualRanges {
            context.fill(block(range.start, range.end, 21, 3), with: .color(.orange))
        }
        if let semantic = editor.project.semantic, semantic.enabled {
            for item in semantic.decisions where item.remove && editor.edit.captions.indices.contains(item.id) {
                let cue = editor.edit.captions[item.id]
                context.fill(block(cue.start, cue.end, 21, trackHeight - 23), with: .color(Color.record.opacity(0.18)))
                context.fill(block(cue.start, cue.end, 21, 3), with: .color(.record))
            }
        }
        for split in editor.project.splits ?? [] {
            let tick = Path(CGRect(x: split * scale - 1, y: 21, width: 2, height: trackHeight - 23))
            context.fill(tick, with: .color(.primary.opacity(0.7)))
        }
        for marker in editor.edit.capture?.markers ?? [] {
            let tick = Path(CGRect(x: marker * scale - 1.5, y: 9, width: 3, height: trackHeight - 11))
            context.fill(tick, with: .color(.yellow.opacity(0.8)))
        }
        if let selected = editor.selection {
            let rect = block(selected.start, selected.end, 20, trackHeight - 21)
            context.fill(rect, with: .color(.yellow.opacity(0.19)))
            context.stroke(rect, with: .color(.yellow), lineWidth: 1.5)
        }
    }

    private func handle(start: Bool, scale: Double) -> some View {
        let edge = start ? editor.project.start : editor.project.end
        return RoundedRectangle(cornerRadius: 3).fill(Color.lavender)
            .frame(width: 8, height: trackHeight - 19)
            .overlay(Capsule().fill(Color.shell.opacity(0.66)).frame(width: 2, height: 16))
            .frame(width: 15, height: trackHeight - 17).contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named(space)).onChanged { value in
                    editor.trim(start: start, to: value.location.x / scale)
                }
            )
            .offset(x: edge * scale - 7.5, y: 17)
            .accessibilityLabel(start ? L("Trim start") : L("Trim end"))
            .accessibilityAdjustableAction { direction in
                editor.trim(start: start, to: edge + (direction == .increment ? 0.1 : -0.1))
            }
    }
}
