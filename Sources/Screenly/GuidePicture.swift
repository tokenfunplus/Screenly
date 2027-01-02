import ScreenlyCore
import SwiftUI

struct GuidePicture: View {
    let edit: Edit
    let step: GuideStep
    let terms: [String]
    let number: Int
    var thumbnail = false
    var branded = false
    var routes = [GuideStep]()
    var onMark: ((CGPoint) -> Void)?
    var jump: ((UUID) -> Void)?
    var loaded: (() -> Void)?
    @State private var image: NSImage?
    @State private var failed = false

    private struct Request: Equatable {
        var url: URL
        var time: Double
        var point: CGPoint?
        var crop: CGRect
        var marker: GuideMarker?
        var number: Int
        var callout: String?
        var terms: [String]
        var masks: [PrivacyMask]?
        var cuts: [TimeSpan]
        var drawings: [CaptureDrawing]?
        var watermark: URL?
        var brand: String?
    }

    private var request: Request {
        Request(
            url: edit.source, time: step.time, point: step.point, crop: step.viewport, marker: step.marker,
            number: number, callout: step.marker == .callout ? step.text : nil, terms: terms, masks: edit.masks,
            cuts: edit.cuts, drawings: edit.capture?.drawings,
            watermark: branded ? edit.style.watermark : nil, brand: branded ? edit.style.brand : nil)
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.14)
            if let image {
                Image(nsImage: image).resizable().scaledToFit()
                    .accessibilityLabel(L("Screenshot"))
                    .overlay {
                        if !thumbnail {
                            GeometryReader { proxy in
                                if let onMark {
                                    Color.clear.contentShape(Rectangle()).onTapGesture { point in
                                        guard proxy.size.width > 0, proxy.size.height > 0 else { return }
                                        onMark(
                                            step.sourcePoint(
                                                CGPoint(x: point.x / proxy.size.width, y: point.y / proxy.size.height)))
                                    }
                                }
                                ForEach(step.targets(in: routes)) { link in
                                    target(link, in: proxy.size)
                                }
                            }
                        }
                    }
            } else if failed {
                if thumbnail {
                    Image(systemName: "photo").accessibilityLabel(L("Screenshot"))
                } else {
                    Text(L("Could not load this frame. Move the playhead and try again."))
                }
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(.rect(cornerRadius: thumbnail ? 6 : 14))
        .task(id: request) {
            image = nil
            failed = false
            do {
                try await Task.sleep(for: .milliseconds(thumbnail ? 210 : 100))
                let data = try await GuideFrames(edit: edit, edge: thumbnail ? 370 : 1600, terms: terms)
                    .png(for: step, stepNumber: number, branded: branded)
                try Task.checkCancellation()
                guard let result = NSImage(data: data) else { throw CreativeIssue.invalid }
                image = result
                loaded?()
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }

    @ViewBuilder
    private func target(_ link: GuideHotspot, in size: CGSize) -> some View {
        if let index = routes.firstIndex(where: { $0.id == link.destination }) {
            let center = step.displayPoint(link.point)
            let title = localizedFormat("Step %d", index + 1)
            Button {
                jump?(link.destination)
            } label: {
                RoundedRectangle(cornerRadius: 11)
                    .fill(Color.mint.opacity(0.13)).frame(width: 55, height: 42)
                    .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Color.mint, lineWidth: 2.5))
                    .overlay(alignment: .topTrailing) {
                        Text("\(index+1)").font(.callout.weight(.bold)).foregroundStyle(.white)
                            .padding(4).background(Color.indigo, in: Circle()).offset(x: 5, y: -8)
                    }
            }
            .buttonStyle(.plain).accessibilityLabel(title).help(title)
            .position(
                x: min(max(center.x * size.width, 28), max(28, size.width - 34)),
                y: min(max(center.y * size.height, 29), max(29, size.height - 23))
            )
            .allowsHitTesting(jump != nil)
            .disabled(jump == nil)
        }
    }
}

struct GuideDemoPlayer: View {
    let guide: StepGuide
    let edit: Edit
    let terms: [String]
    @Environment(\.dismiss) private var dismiss
    @State private var playing = false
    @State private var index = 0
    @State private var ready: UUID?
    @State private var trail = [Int]()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(verbatim: guide.title).lineLimit(1).font(.title2.weight(.semibold))
                Spacer()
                Button(L("Close")) { dismiss() }.keyboardShortcut(.cancelAction)
            }
            if guide.steps.indices.contains(index) {
                let rows = guide.steps
                let step = rows[index]
                ProgressView(value: Double(index + 1), total: Double(rows.count))
                GuidePicture(
                    edit: edit, step: step, terms: terms, number: index + 1, branded: guide.useBrand == true,
                    routes: rows,
                    jump: { id in
                        playing = false
                        if let target = rows.firstIndex(where: { $0.id == id }) { go(to: target) }
                    }, loaded: { ready = step.id }
                )
                .id(step.id)
                .task(id: playing && ready == step.id) {
                    guard playing, ready == step.id else { return }
                    do { try await Task.sleep(for: .seconds(5)) } catch { return }
                    guard playing, ready == step.id else { return }
                    go(to: index + 1)
                }
                HStack(alignment: .top, spacing: 18) {
                    Text(localizedFormat("Step %d", index + 1) + " / \(rows.count)")
                        .font(.headline).foregroundStyle(Color.lavender)
                    ScrollView {
                        Text(verbatim: step.text).font(.title3).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: 68).id(step.id)
                }
                HStack {
                    Button(L("Previous step")) {
                        playing = false
                        if let back = trail.popLast() {
                            ready = nil
                            index = back
                        }
                    }.disabled(trail.isEmpty).keyboardShortcut(.leftArrow, modifiers: [])
                    Button(L("Next step")) {
                        playing = false
                        go(to: index + 1)
                    }.disabled(index + 1 >= rows.count).keyboardShortcut(.rightArrow, modifiers: [])
                    Spacer()
                    Button {
                        if index + 1 == rows.count { restart() }
                        playing.toggle()
                    } label: {
                        Label(playing ? L("Pause") : L("Auto-play"), systemImage: playing ? "pause.fill" : "play.fill")
                    }.buttonStyle(CapsuleButton(fill: .highlight)).disabled(rows.count < 2)
                    Button(L("Restart"), action: restart)
                }
            }
        }
        .buttonStyle(CapsuleButton())
        .padding(24).frame(minWidth: 690, idealWidth: 900, minHeight: 510, idealHeight: 620)
        .background(Color.shell)
    }

    private func go(to target: Int) {
        guard guide.steps.indices.contains(target), index != target else {
            playing = false
            return
        }
        ready = nil
        trail.append(index)
        index = target
        if index + 1 == guide.steps.count { playing = false }
    }

    private func restart() {
        trail = []
        playing = false
        if index != 0 { ready = nil }
        index = 0
    }
}
