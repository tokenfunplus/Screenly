import ScreenlyCore
import SwiftUI

struct GuideRoom: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor
    @ObservedObject var cove: CoveSession
    @State private var previewing = false
    @State private var confirmingSync = false
    @State private var narrate = false

    private var steps: [GuideStep] { editor.visibleGuide?.steps ?? [] }
    private var active: GuideStep? { steps.first { $0.id == editor.selectedStepID } ?? steps.first }
    private var interactive: Bool { studio.tutorial == .interactive }

    var body: some View {
        VStack(spacing: 12) {
            toolbar
            if let step = active {
                GuideDetail(editor: editor, step: step, interactive: interactive).id(step.id)
            } else {
                ContentUnavailableView {
                    Label(
                        L(interactive ? "Interactive demo" : "Illustrated guide"),
                        systemImage: interactive ? "cursorarrow.click" : "doc.richtext")
                } description: {
                    Text(L("Build from the current edit or add a step at the playhead."))
                } actions: {
                    Button(L("Generate steps")) { studio.generateGuide(editor) }
                        .disabled(editor.guidePending || editor.project.guide?.steps.isEmpty == false)
                }
            }
            if let warning = editor.guideWarning {
                Text(warning).foregroundStyle(.orange).font(.callout).lineLimit(2)
            }
        }.padding(18).frame(maxWidth: .infinity, maxHeight: .infinity)
            .buttonStyle(CapsuleButton())
            .onChange(of: editor.guidePending) { wasPending, waiting in
                if wasPending && !waiting && editor.project.guide == nil { studio.generateGuide(editor) }
            }
            .confirmationDialog(
                L("Replace current captions and narration with these steps?"), isPresented: $confirmingSync,
                titleVisibility: .visible
            ) {
                Button(narrate ? L("Sync and narrate") : L("Sync captions")) {
                    studio.syncSteps(editor, narrate: narrate)
                }
                Button(L("Cancel"), role: .cancel) {}
            }
            .sheet(isPresented: $previewing) {
                if let guide = editor.visibleGuide {
                    GuideDemoPlayer(guide: guide, edit: editor.edit, terms: editor.guideTerms)
                }
            }
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            TextField(
                L("Guide title"),
                text: Binding(
                    get: { editor.project.guide?.title ?? "" },
                    set: { editor.project.guide?.title = String($0.prefix(160)) })
            ).font(.title2.weight(.semibold)).textFieldStyle(.plain)
                .disabled(editor.project.guide == nil)
            icon("arrow.uturn.backward", "Undo", editor.undo).disabled(!editor.canUndo).keyboardShortcut("z")
            icon("arrow.uturn.forward", "Redo", editor.redo).disabled(!editor.canRedo)
                .keyboardShortcut("z", modifiers: [.command, .shift])
            Menu {
                Button(L("Sync captions")) {
                    narrate = false
                    confirmingSync = true
                }
                Button(L("Sync and narrate")) {
                    narrate = true
                    confirmingSync = true
                }
                .disabled(
                    !cove.connected
                        || studio.voiceID(editor.visibleGuide?.language ?? InterfaceLanguage.current.resolved) == nil)
            } label: {
                Label(L("Sync to video"), systemImage: "arrow.triangle.2.circlepath")
            }.fixedSize().disabled(editor.guideWarning != nil)
            Menu {
                if !cove.connected {
                    Button(L("Connect Cove")) { studio.present(.cove) }
                } else {
                    Button(cove.vision.isEmpty ? L("Rewrite instructions") : L("Write from screenshots")) {
                        studio.writeGuide(editor)
                    }.disabled(editor.guideWarning != nil || (cove.vision.isEmpty && studio.languageModel.isEmpty))
                    Menu(L("Translate guide")) {
                        ForEach([InterfaceLanguage.english, .chinese, .japanese], id: \.rawValue) { language in
                            Button(language.displayName) {
                                studio.addLanguage(language.resolved, editor: editor, speak: false)
                            }
                            .disabled(editor.project.availableLanguages.contains(language.resolved))
                        }
                    }.disabled(editor.guideWarning != nil || studio.languageModel.isEmpty)
                    Button(L("Refresh models")) { studio.present(.cove) }
                }
            } label: {
                Label(L("Guide AI"), systemImage: "sparkles")
            }.fixedSize()
            if interactive {
                Button {
                    previewing = true
                } label: {
                    Label(L("Play demo"), systemImage: "play.fill")
                }.buttonStyle(CapsuleButton(fill: .highlight)).disabled(editor.guideWarning != nil)
            }
        }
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
    let interactive: Bool
    @State private var drag: Double?
    @State private var adjusting = false
    @State private var placing: UUID?
    private var visible: [GuideStep] { editor.visibleGuide?.steps ?? [] }
    private var index: Int { visible.firstIndex(where: { $0.id == step.id }) ?? 0 }
    private var time: Double { drag ?? editor.edit.outputTime(at: step.time) }
    private var preview: GuideStep {
        var candidate = step
        if let drag { candidate.time = editor.edit.sourceTime(at: drag) }
        return candidate
    }

    var body: some View {
        VStack(spacing: 12) {
            GuidePicture(
                edit: editor.edit, step: preview, terms: editor.guideTerms, number: index + 1,
                branded: editor.project.guide?.useBrand == true, routes: interactive ? visible : [], onMark: mark)
            timing
            HStack(spacing: 10) {
                Text(localizedFormat("Step %d", index + 1)).font(.headline)
                if interactive {
                    routing
                }
                marks
                if step.needsReview == true {
                    Button(L("Mark as reviewed")) { editor.project.guide?.update(step.id) { $0.needsReview = nil } }
                        .foregroundStyle(.orange)
                }
                Spacer()
                icon("arrow.up", "Move step up") { move(-1) }.disabled(index == 0)
                icon("arrow.down", "Move step down") { move(1) }.disabled(index + 1 >= visible.count)
                icon("trash", "Delete step") { editor.project.guide?.remove(step.id) }
            }
            if let placing, let target = visible.firstIndex(where: { $0.id == placing }) {
                HStack {
                    Label(
                        localizedFormat("Click the screenshot to link to step %d.", target + 1),
                        systemImage: "cursorarrow.click"
                    )
                    .foregroundStyle(Color.lavender)
                    Spacer()
                    Button(L("Cancel")) { self.placing = nil }
                }
            } else {
                HStack {
                    Text(
                        L(
                            interactive
                                ? "Click to place a hotspot. Use Branch to add another path."
                                : "Click the screenshot to place a marker.")
                    )
                    .font(.callout).foregroundStyle(Color.muted)
                    Spacer()
                    if editor.edit.style.watermark != nil || editor.edit.style.brand?.isEmpty == false {
                        Toggle(
                            L("Use video branding"),
                            isOn: Binding(
                                get: { editor.project.guide?.useBrand == true },
                                set: { editor.project.guide?.useBrand = $0 }))
                    }
                }
            }
            TextField(
                L("Describe this step"),
                text: Binding(
                    get: { editor.project.guide?.steps.first(where: { $0.id == step.id })?.text ?? "" },
                    set: { value in editor.project.guide?.update(step.id) { $0.text = String(value.prefix(1200)) } }
                ), axis: .vertical
            )
            .textFieldStyle(.plain).lineLimit(2...4).padding(13)
            .background(Color.card, in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.hairline))
        }
        .onChange(of: interactive) { _, _ in placing = nil }
    }

    private var timing: some View {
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
            .onChange(of: drag) { _, value in if value != nil && !adjusting { commitTime() } }
            Text(clockText(time) + String(format: ".%02d", Int(time * 100) % 100)).monospacedDigit()
            Menu {
                ForEach([1.0, 1.5, 2.0, 3.0], id: \.self) { level in
                    Button(level == 1 ? L("Full frame") : String(format: "%.1f×", level)) {
                        editor.project.guide?.update(step.id) { $0.cropZoom = level }
                    }
                }
            } label: {
                Label(
                    (step.cropZoom ?? 1) == 1 ? L("Full frame") : String(format: "%.1f×", step.cropZoom ?? 1),
                    systemImage: "crop")
            }.fixedSize().disabled(step.point == nil && (step.branches ?? []).isEmpty)
        }
    }

    private var marks: some View {
        Menu {
            Button(L("Arrow")) { editor.project.guide?.update(step.id) { $0.marker = .arrow } }
            Button(L("Step number")) { editor.project.guide?.update(step.id) { $0.marker = .number } }
            Button(L("Callout")) { editor.project.guide?.update(step.id) { $0.marker = .callout } }
            Divider()
            Button(L("Remove marker")) {
                editor.project.guide?.update(step.id) {
                    $0.point = nil
                    $0.destination = nil
                    if ($0.branches ?? []).isEmpty { $0.cropZoom = nil }
                }
            }
        } label: {
            Label(L("Marker"), systemImage: "arrow.up.right.circle")
        }.fixedSize().disabled(step.point == nil)
    }

    @ViewBuilder
    private var routing: some View {
        let options = Array(visible.enumerated()).filter { $0.element.id != step.id }
        let selected = visible.firstIndex(where: { $0.id == step.destination })
        Menu {
            Button(L("Next step")) { editor.project.guide?.update(step.id) { $0.destination = nil } }
            ForEach(options, id: \.element.id) { index, target in
                Button(localizedFormat("Step %d", index + 1)) {
                    editor.project.guide?.update(step.id) { $0.destination = target.id }
                }
            }
        } label: {
            Label(selected.map { localizedFormat("Step %d", $0 + 1) } ?? L("Next step"), systemImage: "link")
        }.fixedSize().disabled(step.point == nil || options.isEmpty)
        Menu {
            ForEach(options, id: \.element.id) { index, target in
                Button(localizedFormat("Link to step %d", index + 1)) { placing = target.id }
                    .disabled((step.branches ?? []).count >= GuideStep.maximumBranches)
            }
            if let links = step.branches, !links.isEmpty {
                Divider()
                ForEach(links) { link in
                    if let i = visible.firstIndex(where: { $0.id == link.destination }) {
                        Button(localizedFormat("Remove link to step %d", i + 1), role: .destructive) {
                            editor.project.guide?.update(step.id) { $0.branches?.removeAll { $0.id == link.id } }
                        }
                    }
                }
            }
        } label: {
            Label(L("Branch"), systemImage: "arrow.triangle.branch")
        }.fixedSize().disabled(options.isEmpty)
    }

    private func mark(_ point: CGPoint) {
        if let placing, visible.contains(where: { $0.id == placing }) {
            editor.project.guide?.update(step.id) { step in
                var links = step.branches ?? []
                guard links.count < GuideStep.maximumBranches else { return }
                links.append(GuideHotspot(point: point, destination: placing))
                step.branches = links
            }
            self.placing = nil
        } else {
            editor.project.guide?.update(step.id) { $0.point = point }
        }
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
