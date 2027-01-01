import ScreenlyCore
import SwiftUI

struct Timeline: View {
    @ObservedObject var editor: Editor
    private let space = "source timeline"

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let duration = editor.edit.duration
            let scale = width / duration
            let position = editor.edit.sourceTime(at: editor.time) * scale
            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    let ticks = max(1, min(Int(duration), Int(size.width / 94)))
                    for index in 0...ticks {
                        let ratio = Double(index) / Double(ticks)
                        let label = Text(clockText(index == ticks ? duration : (duration * ratio).rounded())).font(
                            .caption.monospacedDigit()
                        ).foregroundColor(.muted)
                        context.draw(
                            label, at: CGPoint(x: size.width * ratio, y: 7),
                            anchor: index == 0 ? .leading : index == ticks ? .trailing : .center)
                    }
                    let track = CGRect(x: 0, y: 24, width: width, height: 68)
                    context.fill(Path(roundedRect: track, cornerRadius: 7), with: .color(.highlight.opacity(0.24)))
                    if let levels = editor.analysis?.waveform, !levels.isEmpty {
                        for i in 0..<Int(width / 3) {
                            let amp = levels[min(levels.count - 1, Int(Double(i * 3) / width * Double(levels.count)))]
                            let h = max(2, 42 * amp)
                            context.fill(
                                Path(CGRect(x: CGFloat(i * 3), y: 61 - h / 2, width: 2, height: h)),
                                with: .color(.lavender.opacity(0.85)))
                        }
                    }
                    for click in editor.edit.clicks {
                        context.fill(
                            Path(ellipseIn: CGRect(x: click.time * scale - 3, y: 29, width: 6, height: 6)),
                            with: .color(.mint))
                    }
                    for cut in editor.edit.cuts {
                        let start = scale * cut.start
                        let rect = CGRect(x: start, y: 24, width: scale * cut.duration, height: 68)
                        context.fill(Path(rect), with: .color(Color.shell.opacity(0.86)))
                    }
                    if let edit = editor.project.semantic, edit.enabled {
                        for item in edit.decisions where item.remove {
                            let cue = editor.edit.captions[item.id]
                            let area = CGRect(
                                x: scale * cue.start, y: 24, width: scale * (cue.end - cue.start), height: 68)
                            context.fill(Path(area), with: .color(.record.opacity(0.18)))
                            context.fill(
                                Path(CGRect(x: area.minX, y: 24, width: area.width, height: 3)), with: .color(.record))
                        }
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .named(space)).onChanged { value in
                        editor.pause()
                        editor.seek(editor.edit.outputTime(at: value.location.x / scale))
                    })
                Rectangle().fill(.white).frame(width: 2, height: 80).offset(x: position - 1, y: 18)
                    .allowsHitTesting(false)
                handle(start: true, scale: scale)
                handle(start: false, scale: scale)
            }.coordinateSpace(name: space)
        }.frame(height: 103).padding(.horizontal, 27).padding(.bottom, 16)
    }

    private func handle(start: Bool, scale: Double) -> some View {
        let edge = start ? editor.project.start : editor.project.end
        return RoundedRectangle(cornerRadius: 4).fill(Color.lavender)
            .frame(width: 10, height: 68)
            .overlay(Capsule().fill(Color.shell.opacity(0.66)).frame(width: 2, height: 16))
            .frame(width: 20, height: 73).contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named(space)).onChanged { value in
                    editor.trim(start: start, to: value.location.x / scale)
                }
            )
            .offset(x: edge * scale - 10, y: 21.5)
            .accessibilityLabel(start ? L("Trim start") : L("Trim end"))
            .accessibilityAdjustableAction { direction in
                editor.trim(start: start, to: edge + (direction == .increment ? 0.1 : -0.1))
            }
    }
}
