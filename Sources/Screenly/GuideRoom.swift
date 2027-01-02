import ScreenlyCore
import SwiftUI

struct GuideRoom: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor
    @ObservedObject var cove: CoveSession
    @State private var selected: UUID?
    @State private var replacing = false

    private var steps: [GuideStep] { editor.visibleGuide?.steps ?? [] }
    private var active: GuideStep? { steps.first { $0.id == selected } ?? steps.first }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            VStack(spacing: 14) {
                toolbar
                if let step = active {
                    GuideDetail(editor: editor, step: step).id(step.id)
                } else {
                    ContentUnavailableView {
                        Label(L("Illustrated guide"), systemImage: "doc.richtext")
                    } description: {
                        Text(L("Build from the current edit or add a step at the playhead."))
                    } actions: {
                        HStack {
                            Button(L("Generate steps")) { regenerate() }
                            Button(L("Add step at playhead")) { addStep() }
                        }.disabled(editor.guidePending)
                    }
                }
                if let warning = editor.guideWarning {
                    Text(warning).foregroundStyle(.orange).font(.callout).lineLimit(2)
                }
            }.padding(20).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(CapsuleButton())
        .confirmationDialog(
            L("Replace all steps, including hidden steps?"), isPresented: $replacing,
            titleVisibility: .visible
        ) {
            Button(L("Regenerate steps"), role: .destructive) { studio.generateGuide(editor) }
            Button(L("Cancel"), role: .cancel) {}
        }
        .onChange(of: editor.guidePending) { wasPending, waiting in
            if wasPending && !waiting && editor.project.guide == nil { studio.generateGuide(editor) }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(localizedFormat("%d steps", steps.count)).font(.headline)
                Spacer()
                icon("plus", "Add step") { addStep() }.disabled(editor.guidePending)
                icon("arrow.clockwise", "Regenerate steps", regenerate).disabled(editor.guidePending)
            }.padding(.horizontal, 15).padding(.top, 20)
            let omitted = (editor.project.guide?.steps.count ?? 0) - steps.count
            if omitted > 0 {
                Text(localizedFormat("%d steps hidden by video cuts", omitted))
                    .font(.callout).foregroundStyle(.orange).padding(.horizontal, 15)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 6) {
                        let rows = steps
                        let current = active?.id
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, step in
                            Button {
                                selected = step.id
                                editor.seek(editor.edit.outputTime(at: step.time))
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(localizedFormat("Step %d", index + 1)).font(.headline)
                                        Spacer()
                                        Text(clockText(editor.edit.outputTime(at: step.time))).font(
                                            .callout.monospacedDigit())
                                    }.foregroundStyle(current == step.id ? Color.lavender : Color.muted)
                                    Text(verbatim: step.text).lineLimit(2).multilineTextAlignment(.leading)
                                }.frame(maxWidth: .infinity, alignment: .leading).padding(12)
                                    .background(
                                        current == step.id ? Color.highlight.opacity(0.2) : Color.card,
                                        in: .rect(cornerRadius: 10)
                                    )
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain).id(step.id)
                                .accessibilityAddTraits(current == step.id ? .isSelected : [])
                        }
                    }.padding(.horizontal, 12)
                }
                .onChange(of: active?.id, initial: true) { _, id in
                    selected = id
                    if let id { proxy.scrollTo(id) }
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 9) {
                Label(L("Screenshot privacy"), systemImage: "checkmark.shield").font(.headline)
                TextField(L("Names or phrases, separated by commas"), text: $editor.privacyTerms)
                    .textFieldStyle(.roundedBorder)
                Text(L("Masks and automatic blur apply to screenshots. Extra terms last for this session."))
                    .foregroundStyle(Color.muted).font(.callout).fixedSize(horizontal: false, vertical: true)
                PrivacyReviewButton(studio: studio, editor: editor)
            }.padding(.horizontal, 16).padding(.bottom, 16)
        }.frame(width: 284).background(Color.white.opacity(0.018))
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            TextField(
                L("Guide title"),
                text: Binding(
                    get: { editor.project.guide?.title ?? "" },
                    set: { editor.project.guide?.title = String($0.prefix(160)) }
                )
            ).font(.title2.weight(.semibold)).textFieldStyle(.plain)
                .disabled(editor.project.guide == nil)
            icon("arrow.uturn.backward", "Undo", editor.undo).disabled(!editor.canUndo).keyboardShortcut("z")
            icon("arrow.uturn.forward", "Redo", editor.redo).disabled(!editor.canRedo)
                .keyboardShortcut("z", modifiers: [.command, .shift])
            Menu {
                if !cove.connected {
                    Button(L("Connect Cove")) { studio.present(.cove) }
                } else {
                    Button(cove.vision.isEmpty ? L("Rewrite instructions") : L("Write from screenshots")) {
                        studio.writeGuide(editor)
                    }.disabled(editor.guideWarning != nil || (cove.vision.isEmpty && studio.languageModel.isEmpty))
                    Menu(L("Translate guide")) {
                        ForEach([InterfaceLanguage.english, .chinese, .japanese], id: \.rawValue) { language in
                            Button(language.displayName) { studio.writeGuide(editor, translation: language) }
                        }
                    }.disabled(editor.guideWarning != nil || studio.languageModel.isEmpty)
                    Button(L("Refresh models")) { studio.present(.cove) }
                }
            } label: {
                Label(L("Guide AI"), systemImage: "sparkles")
            }.fixedSize()
        }
    }

    private func regenerate() {
        if editor.project.guide?.steps.isEmpty == false {
            replacing = true
        } else {
            studio.generateGuide(editor)
        }
    }

    private func addStep() {
        let current = active
        let time = current.map { editor.edit.outputTime(at: $0.time) + 2 } ?? editor.time
        let source = editor.edit.sourceTime(at: min(time, max(0, editor.duration - 0.08)))
        guard var step = GuidePlanner.step(at: source, in: editor.edit) else { return }
        if StepGuide.isSensitive(step.text, terms: editor.guideTerms) { step.text = "" }
        if editor.project.guide == nil {
            editor.project.guide = StepGuide(title: L("Untitled guide"), steps: [step])
        } else {
            editor.project.guide?.insert(step, after: current?.id)
        }
        selected = step.id
        editor.seek(editor.edit.outputTime(at: source))
    }
}

private func icon(_ image: String, _ label: String, _ action: @escaping () -> Void) -> some View {
    Button(action: action) {
        Image(systemName: image).accessibilityLabel(L(label))
    }.help(L(label))
}

private struct GuideDetail: View {
    @ObservedObject var editor: Editor
    let step: GuideStep
    @State private var drag: Double?
    @State private var adjusting = false
    private var visible: [GuideStep] { editor.visibleGuide?.steps ?? [] }
    private var index: Int { visible.firstIndex(where: { $0.id == step.id }) ?? 0 }
    private var time: Double { drag ?? editor.edit.outputTime(at: step.time) }
    private var preview: GuideStep {
        var candidate = step
        if let drag { candidate.time = editor.edit.sourceTime(at: drag) }
        return candidate
    }

    var body: some View {
        GuidePicture(edit: editor.edit, step: preview, terms: editor.guideTerms) { point in
            editor.project.guide?.update(step.id) { $0.point = point }
        }
        HStack(spacing: 12) {
            Label(L("Screenshot"), systemImage: "photo")
            Slider(
                value: Binding(get: { time }, set: { drag = $0 }),
                in: 0...max(time, editor.duration - 0.02, 0.001),
                onEditingChanged: { moving in
                    adjusting = moving
                    if !moving { commitTime() }
                }
            )
            .accessibilityLabel(L("Screenshot time"))
            .onChange(of: drag) { _, value in
                if value != nil && !adjusting { commitTime() }
            }
            Text(clockText(time) + String(format: ".%02d", Int(time * 100) % 100)).monospacedDigit()
            Button(L("Remove marker")) {
                editor.project.guide?.update(step.id) { $0.point = nil }
            }.disabled(step.point == nil)
        }
        HStack(spacing: 10) {
            Text(localizedFormat("Step %d", index + 1)).font(.headline)
            Text(L("Click the screenshot to place a marker.")).font(.callout).foregroundStyle(Color.muted)
            Spacer()
            icon("arrow.up", "Move step up") { move(-1) }.disabled(index == 0)
            icon("arrow.down", "Move step down") { move(1) }.disabled(index + 1 >= visible.count)
            icon("trash", "Delete step") { editor.project.guide?.steps.removeAll { $0.id == step.id } }
        }
        TextField(
            L("Describe this step"),
            text: Binding(
                get: { editor.project.guide?.steps.first(where: { $0.id == step.id })?.text ?? "" },
                set: { value in editor.project.guide?.update(step.id) { $0.text = String(value.prefix(1200)) } }
            ), axis: .vertical
        )
        .textFieldStyle(.plain).lineLimit(3...5).padding(13).background(Color.card, in: .rect(cornerRadius: 10))
    }

    private func commitTime() {
        guard let drag else { return }
        let value = editor.edit.sourceTime(at: drag)
        if GuidePlanner.step(at: value, in: editor.edit) != nil {
            editor.project.guide?.update(step.id) { $0.time = value }
            editor.seek(drag)
        }
        self.drag = nil
    }

    private func move(_ direction: Int) {
        let rows = visible
        let target = index + direction
        guard rows.indices.contains(target) else { return }
        editor.project.guide?.swap(step.id, with: rows[target].id)
    }
}

private struct GuidePicture: View {
    let edit: Edit
    let step: GuideStep
    let terms: [String]
    var onMark: (CGPoint) -> Void
    @State private var image: NSImage?
    @State private var failed = false

    private struct Request: Equatable {
        var time: Double
        var point: CGPoint?
        var terms: [String]
        var masks: [PrivacyMask]?
        var cuts: [TimeSpan]
        var drawings: [CaptureDrawing]?
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.23)
            if let image {
                Image(nsImage: image).resizable().scaledToFit()
                    .accessibilityLabel(L("Screenshot"))
                    .overlay {
                        GeometryReader { proxy in
                            Color.clear.contentShape(Rectangle()).onTapGesture { point in
                                guard proxy.size.width > 0, proxy.size.height > 0 else { return }
                                onMark(CGPoint(x: point.x / proxy.size.width, y: point.y / proxy.size.height))
                            }
                        }
                    }
            } else if failed {
                Text(L("Could not load this frame. Move the playhead and try again."))
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(.rect(cornerRadius: 12))
        .task(
            id: Request(
                time: step.time, point: step.point, terms: terms, masks: edit.masks,
                cuts: edit.cuts, drawings: edit.capture?.drawings)
        ) {
            image = nil
            failed = false
            do {
                try await Task.sleep(for: .milliseconds(110))
                let png = try await GuideFrames(edit: edit, terms: terms).png(for: step)
                try Task.checkCancellation()
                guard let result = NSImage(data: png) else { throw CreativeIssue.invalid }
                image = result
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }
}
