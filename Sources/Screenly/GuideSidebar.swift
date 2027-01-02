import ScreenlyCore
import SwiftUI

/// Reused by the timeline, the illustrated guide, and the interactive demo.
struct GuideSidebar: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor
    @State private var replacing = false
    @State private var showPrivacy = false

    private var steps: [GuideStep] { editor.visibleGuide?.steps ?? [] }
    private var current: GuideStep? { steps.first { $0.id == editor.selectedStepID } ?? steps.first }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(localizedFormat("%d steps", steps.count)).font(.headline)
                Spacer()
                Button {
                    addStep()
                } label: {
                    Image(systemName: "plus").accessibilityLabel(L("Add step"))
                }
                .help(L("Add step")).disabled(editor.guidePending)
                if editor.project.guide != nil {
                    Menu {
                        Button(L("Regenerate steps")) { replacing = true }.disabled(editor.guidePending)
                        if let current {
                            Divider()
                            stepActions(current)
                        }
                    } label: {
                        Image(systemName: "ellipsis").accessibilityLabel(L("Step actions"))
                    }.menuStyle(.borderlessButton).fixedSize().menuIndicator(.hidden)
                        .help(L("Step actions"))
                }
            }.padding(.horizontal, 14).padding(.top, 15)
            let omitted = (editor.project.guide?.steps.count ?? 0) - steps.count
            if omitted > 0 {
                Text(localizedFormat("%d steps hidden by video cuts", omitted))
                    .font(.callout).foregroundStyle(.orange).padding(.horizontal, 15)
            }
            if steps.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "rectangle.stack").font(.title).foregroundStyle(Color.lavender)
                    Text(L("Build from the current edit or add a step at the playhead."))
                        .foregroundStyle(.secondary).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(L("Generate steps")) {
                        if editor.project.guide?.steps.isEmpty == false {
                            replacing = true
                        } else {
                            studio.generateGuide(editor)
                        }
                    }.disabled(editor.guidePending)
                }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(14)
            } else {
                stepList
            }
            Divider()
            if let current {
                Menu {
                    Button(L("Record this step again")) { studio.recordReplacement(editor, step: current) }
                    Button(L("Replace with movie…")) { studio.importReplacement(editor, step: current) }
                } label: {
                    Label(L("Replace step"), systemImage: "rectangle.2.swap")
                }.padding(.horizontal, 14)
            }
            if studio.tutorial.usesGuide {
                DisclosureGroup(isExpanded: $showPrivacy) {
                    VStack(alignment: .leading, spacing: 9) {
                        TextField(L("Names or phrases, separated by commas"), text: $editor.privacyTerms)
                            .textFieldStyle(.roundedBorder)
                        Text(L("Masks and automatic blur apply to screenshots. Extra terms last for this session."))
                            .foregroundStyle(Color.muted).font(.callout).fixedSize(horizontal: false, vertical: true)
                        PrivacyReviewButton(studio: studio, editor: editor)
                    }.padding(.top, 8)
                } label: {
                    Label(L("Screenshot privacy"), systemImage: "checkmark.shield").font(.headline)
                }.padding(.horizontal, 14)
            }
        }
        .padding(.bottom, 16)
        .frame(minWidth: 205, idealWidth: 236, maxWidth: 290)
        .background(Color.primary.opacity(0.02))
        .buttonStyle(CapsuleButton())
        .confirmationDialog(
            L("Replace all steps, including hidden steps?"), isPresented: $replacing,
            titleVisibility: .visible
        ) {
            Button(L("Regenerate steps"), role: .destructive) { studio.generateGuide(editor) }
            Button(L("Cancel"), role: .cancel) {}
        }
    }

    private var stepList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 8) {
                    let selected = current?.id
                    ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                        row(index, step: step, selected: step.id == selected)
                            .id(step.id).contextMenu { stepActions(step) }
                    }
                }.padding(.horizontal, 10)
            }
            .onChange(of: current?.id, initial: true) { _, id in
                editor.selectedStepID = id
                if let id { proxy.scrollTo(id) }
            }
        }
    }

    private func row(_ index: Int, step: GuideStep, selected: Bool) -> some View {
        Button {
            editor.pause()
            editor.selectedStepID = step.id
            editor.seek(editor.edit.outputTime(at: step.time))
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                GuidePicture(
                    edit: editor.edit, step: step, terms: editor.guideTerms, number: index + 1, thumbnail: true
                )
                .frame(height: 96).allowsHitTesting(false)
                HStack {
                    Text(localizedFormat("Step %d", index + 1)).font(.callout.weight(.semibold))
                    if step.needsReview == true {
                        Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
                            .accessibilityLabel(L("Review this step"))
                    }
                    Spacer()
                    Text(clockText(editor.edit.outputTime(at: step.time))).font(.callout.monospacedDigit())
                }.foregroundStyle(selected ? Color.lavender : Color.muted)
                Text(verbatim: step.text).lineLimit(2).font(.callout)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(10)
            .background(selected ? Color.highlight.opacity(0.14) : Color.card, in: .rect(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12).strokeBorder(selected ? Color.highlight : .clear, lineWidth: 1.5)
            )
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private func stepActions(_ step: GuideStep) -> some View {
        let rows = steps
        let index = rows.firstIndex(where: { $0.id == step.id }) ?? 0
        if step.needsReview == true {
            Button(L("Mark as reviewed")) { editor.project.guide?.update(step.id) { $0.needsReview = nil } }
            Divider()
        }
        Button(L("Record this step again")) { studio.recordReplacement(editor, step: step) }
        Button(L("Replace with movie…")) { studio.importReplacement(editor, step: step) }
        Divider()
        if index > 0 {
            Button(L("Move step up")) { editor.project.guide?.swap(step.id, with: rows[index - 1].id) }
        }
        if rows.indices.contains(index + 1) {
            let next = rows[index + 1]
            Button(L("Move step down")) { editor.project.guide?.swap(step.id, with: next.id) }
            Button(L("Merge with next step")) {
                editor.project.guide?.merge(step.id, with: next.id)
                editor.selectedStepID = step.id
            }.disabled(step.text.count + next.text.count + 1 > 1200)
        }
        Button(L("Delete step"), role: .destructive) { editor.project.guide?.remove(step.id) }
    }

    private func addStep() {
        let time: Double
        if studio.tutorial.usesGuide, let step = current {
            time = editor.edit.outputTime(at: step.time) + 2
        } else {
            time = editor.time
        }
        let source = editor.edit.sourceTime(at: min(time, max(0, editor.duration - 0.08)))
        guard var step = GuidePlanner.step(at: source, in: editor.edit) else { return }
        if StepGuide.isSensitive(step.text, terms: editor.guideTerms) { step.text = "" }
        if editor.project.guide == nil {
            editor.project.guide = StepGuide(title: L("Untitled guide"), steps: [step])
        } else {
            let after = current?.id
            editor.project.guide?.insert(step, after: after)
        }
        editor.selectedStepID = step.id
        editor.seek(editor.edit.outputTime(at: source))
    }
}
