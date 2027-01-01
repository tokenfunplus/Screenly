import AVFoundation
import ScreenlyCore
import SwiftUI

struct PrivacyTools: View {
    @ObservedObject var editor: Editor
    @State private var drawing = false
    private var masks: [PrivacyMask] { editor.project.edit.masks ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                editor.pause()
                drawing = true
            } label: {
                Label(L("Draw a mask…"), systemImage: "rectangle.dashed")
            }.buttonStyle(CapsuleButton())
            Text(L("Use solid masks for sensitive details. Blur can leave text readable."))
                .font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            if !masks.isEmpty {
                Text(localizedFormat("%d privacy masks", masks.count)).font(.headline)
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(masks.indices, id: \.self) { index in
                        maskRow(masks[index], index: index)
                    }
                }
            }
        }.sheet(isPresented: $drawing) {
            MaskSheet(editor: editor)
        }
    }

    private func maskRow(_ mask: PrivacyMask, index: Int) -> some View {
        HStack(spacing: 8) {
            let start = editor.edit.outputTime(at: mask.start)
            let end = editor.edit.outputTime(at: mask.end)
            Button {
                editor.pause()
                editor.seek(start + min(0.08, (end - start) / 2))
            } label: {
                HStack(spacing: 6) {
                    if mask.path != nil {
                        Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                            .accessibilityLabel(L("Tracked mask"))
                    }
                    Rectangle().strokeBorder(Color.muted).frame(width: 24, height: 16)
                        .overlay(alignment: .topLeading) {
                            Rectangle().frame(width: max(2, mask.width * 24), height: max(2, mask.height * 16))
                                .offset(x: mask.x * 24, y: mask.y * 16)
                        }.clipped()
                    Text(maskTimes(mask.start, mask.end)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.72)
                }
            }.buttonStyle(.plain).foregroundStyle(Color.lavender)
                .disabled(end <= start)
                .help(end > start ? L("Jump to mask") : L("Outside the current edit"))
            Spacer(minLength: 0)
            Picker(
                L("Mask effect"),
                selection: Binding(
                    get: { mask.effect ?? .solid },
                    set: { effect in
                        guard masks.indices.contains(index), masks[index] == mask else { return }
                        editor.project.edit.masks?[index].effect = effect
                    })
            ) {
                Text(L("Solid")).tag(PrivacyMask.Effect.solid)
                Text(L("Blur")).tag(PrivacyMask.Effect.gaussian)
            }.labelsHidden().controlSize(.small).fixedSize()
            Button {
                guard masks.indices.contains(index), masks[index] == mask else { return }
                editor.project.edit.masks?.remove(at: index)
            } label: {
                Image(systemName: "trash").accessibilityLabel(L("Remove mask"))
            }.buttonStyle(.plain).help(L("Remove mask"))
        }
    }
}

private func maskTimes(_ start: Double, _ end: Double) -> String {
    clockText(start) + " – " + clockText(end)
}

private struct MaskSheet: View {
    @ObservedObject var editor: Editor
    @Environment(\.dismiss) private var dismiss
    @State private var useSelection = true
    @State private var effect = PrivacyMask.Effect.solid
    @State private var frame: CGImage?
    @State private var failed = false
    @State private var area = CGRect.zero

    private var range: TimeSpan {
        if useSelection, let selection = editor.selection { return selection }
        return TimeSpan(start: editor.project.start, end: editor.project.end)
    }

    private var timestamp: Double {
        let start = editor.edit.outputTime(at: range.start)
        let end = editor.edit.outputTime(at: range.end)
        let position = min(max(editor.time, start), max(start, end - 0.04))
        return min(max(editor.edit.sourceTime(at: position), range.start), max(range.start, range.end - 0.01))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(L("Draw a privacy mask")).font(.title2.bold())
                Spacer()
                Text(maskTimes(range.start, range.end)).monospacedDigit().foregroundStyle(Color.muted)
            }
            Text(L("Drag across the original frame. The mask stays in the same place throughout the chosen range."))
                .fixedSize(horizontal: false, vertical: true)
            ZStack {
                Color.black
                if let frame {
                    Image(decorative: frame, scale: 1).resizable().scaledToFit()
                        .overlay { drawingSurface(for: frame) }
                } else if failed {
                    Text(L("Could not load this frame. Move the playhead and try again."))
                } else {
                    ProgressView()
                }
            }.frame(width: 700, height: 360).clipped()
            HStack {
                field(L("Left"), \.origin.x)
                Spacer()
                field(L("Top"), \.origin.y)
                Spacer()
                field(L("Width"), \.size.width)
                Spacer()
                field(L("Height"), \.size.height)
            }.disabled(frame == nil)
            HStack {
                if editor.selection != nil {
                    Picker(L("Mask range"), selection: $useSelection) {
                        Text(L("Selection")).tag(true)
                        Text(L("Full trim")).tag(false)
                    }.pickerStyle(.segmented).frame(width: 290)
                } else {
                    Text(L("Full trim"))
                }
                Spacer()
                Picker(L("Mask effect"), selection: $effect) {
                    Text(L("Solid")).tag(PrivacyMask.Effect.solid)
                    Text(L("Blur")).tag(PrivacyMask.Effect.gaussian)
                }.pickerStyle(.segmented).frame(width: 250)
            }
            HStack {
                if effect == .gaussian {
                    Text(L("Blur can leave text readable.")).foregroundStyle(.orange)
                }
                Spacer()
                Button(L("Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(L("Add mask")) {
                    let mask = PrivacyMask(
                        start: range.start, end: range.end,
                        x: area.minX, y: area.minY, width: area.width, height: area.height, effect: effect)
                    editor.project.edit.masks = (editor.project.edit.masks ?? []) + [mask]
                    editor.seek(editor.edit.outputTime(at: timestamp))
                    dismiss()
                }.keyboardShortcut(.defaultAction).disabled(frame == nil || area.isEmpty || range.end <= range.start)
            }
        }.padding(24).background(Color.card).preferredColorScheme(.dark).controlSize(.regular)
            .task(id: timestamp) { await loadFrame(at: timestamp) }
    }

    private func field(_ title: String, _ path: WritableKeyPath<CGRect, CGFloat>) -> some View {
        let value = Binding<Double>(
            get: { Double(area[keyPath: path]) * 100 },
            set: { input in
                guard input.isFinite else { return }
                var rect = area
                rect[keyPath: path] = min(1, max(0, input / 100))
                if path == \.origin.x || path == \.origin.y {
                    rect.origin.x = min(rect.origin.x, 1 - rect.width)
                    rect.origin.y = min(rect.origin.y, 1 - rect.height)
                } else {
                    rect.size.width = min(rect.width, 1 - rect.origin.x)
                    rect.size.height = min(rect.height, 1 - rect.origin.y)
                }
                area = rect
            })
        return HStack(spacing: 4) {
            Text(title)
            TextField(title, value: value, format: .number.precision(.fractionLength(0...2)))
                .frame(width: 65).multilineTextAlignment(.trailing).textFieldStyle(.roundedBorder)
                .accessibilityLabel(title + " %")
            Text("%").foregroundStyle(Color.muted)
        }
    }

    private func drawingSurface(for frame: CGImage) -> some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack(alignment: .topLeading) {
                Color.clear
                if !area.isEmpty {
                    if effect == .gaussian {
                        Image(decorative: frame, scale: 1).resizable().blur(radius: 7, opaque: true)
                            .mask(alignment: .topLeading) {
                                Rectangle().frame(width: area.width * size.width, height: area.height * size.height)
                                    .offset(x: area.minX * size.width, y: area.minY * size.height)
                            }
                    }
                    Rectangle()
                        .fill(effect == .solid ? Color.black : Color.clear)
                        .overlay { Rectangle().strokeBorder(Color.white, lineWidth: 1.5) }
                        .frame(width: area.width * size.width, height: area.height * size.height)
                        .offset(x: area.minX * size.width, y: area.minY * size.height)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 1).onChanged { drag in
                    let rect = CGRect(
                        x: min(drag.startLocation.x, drag.location.x),
                        y: min(drag.startLocation.y, drag.location.y),
                        width: abs(drag.translation.width), height: abs(drag.translation.height)
                    )
                    .intersection(CGRect(origin: .zero, size: size))
                    guard rect.width >= 2, rect.height >= 2 else {
                        area = .zero
                        return
                    }
                    area = CGRect(
                        x: rect.minX / size.width, y: rect.minY / size.height,
                        width: rect.width / size.width, height: rect.height / size.height)
                })
        }
    }

    private func loadFrame(at time: Double) async {
        failed = false
        frame = nil
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: editor.project.edit.source))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1600, height: 1200)
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.15, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.15, preferredTimescale: 600)
        do {
            let image = try await generator.image(at: CMTime(seconds: time, preferredTimescale: 60000)).image
            guard !Task.isCancelled else { return }
            frame = image
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }
}
