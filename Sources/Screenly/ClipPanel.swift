import AppKit
import ScreenlyCore
import SwiftUI
import UniformTypeIdentifiers

struct ClipDraft: Sendable {
    var original: Project
    var source: Project
    var clips: [ProjectClip]
    var bySteps: Bool

    @MainActor init(_ editor: Editor, bySteps: Bool = false) {
        let original = editor.project
        var source = original
        source.lockPauses(editor.analysis?.silences ?? [])
        self.original = original
        self.source = source
        self.bySteps = bySteps
        clips = ProjectClip.timeline(source, bySteps: bySteps)
    }
}

struct ClipRecordingRequest: Sendable {
    let draft: ClipDraft
    let index: Int?

    func assemble(with project: Project, in directory: URL) async throws -> Project {
        var clips = draft.clips
        if let index {
            clips[index] = clips[index].replacing(with: project)
        } else {
            clips.append(ProjectClip(project))
        }
        return try await ProjectClip.assemble(clips, using: draft.source, in: directory)
    }
}

extension Studio {
    private func request(for editor: Editor, step: GuideStep) -> ClipRecordingRequest? {
        guard canNavigate, self.editor === editor else { return nil }
        guard !editor.guidePending else {
            issue = L("Waiting for audio analysis")
            return nil
        }
        let draft = ClipDraft(editor, bySteps: true)
        guard let index = draft.clips.firstIndex(where: { $0.range.start <= step.time && step.time < $0.range.end }),
            (editor.visibleGuide?.steps.filter { $0.time == step.time }.count ?? 0) == 1
        else {
            issue = L("Choose a distinct frame for this step first.")
            return nil
        }
        return ClipRecordingRequest(draft: draft, index: index)
    }

    func recordReplacement(_ editor: Editor, step: GuideStep) {
        if let request = request(for: editor, step: step) { beginClip(request) }
    }

    func importReplacement(_ editor: Editor, step: GuideStep) {
        guard let request = request(for: editor, step: step) else { return }
        pickClips(editor, request: request, finish: true)
    }

    func beginClip(_ request: ClipRecordingRequest) {
        guard canNavigate, let editor, editor.project == request.draft.original else { return }
        do { try editor.project.save(to: editor.file) } catch {
            issue = error.localizedDescription
            return
        }
        home()
        pendingClip = request
    }

    func pickClips(_ editor: Editor, request: ClipRecordingRequest, finish: Bool = false) {
        guard canNavigate, let window, self.editor === editor else { return }
        editor.pause()
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.movie]
        picker.allowsMultipleSelection = request.index == nil
        picker.beginSheetModal(for: window) { [weak self] response in
            guard let self, response == .OK, !picker.urls.isEmpty, self.editor === editor,
                editor.project == request.draft.original
            else { return }
            let files = picker.urls
            self.runJob(L("Preparing clips")) {
                var draft = request.draft
                for url in files {
                    try Task.checkCancellation()
                    let clip =
                        url == draft.source.edit.source ? ProjectClip(draft.source) : try await ProjectClip.open(url)
                    if let i = request.index {
                        draft.clips[i] = draft.clips[i].replacing(with: clip.project)
                    } else {
                        draft.clips.append(clip)
                    }
                }
                guard editor.project == draft.original else { throw CreativeIssue.invalid }
                editor.clipDraft = draft
                if finish { try await self.makeSequence(draft) }
            }
        }
    }

    func makeSequence(_ draft: ClipDraft) async throws {
        guard editor?.project == draft.original else { throw CreativeIssue.invalid }
        let result = try await ProjectClip.assemble(draft.clips, using: draft.source, in: Self.recordings())
        try installProject(result, newRecording: false)
    }
}

struct PendingClipBanner: View {
    @ObservedObject var studio: Studio

    var body: some View {
        if let request = studio.pendingClip {
            HStack(spacing: 12) {
                Image(systemName: "film.stack").foregroundStyle(Color.lavender)
                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        request.index.map { localizedFormat("Replacing clip %d", $0 + 1) }
                            ?? L("Recording an extra clip")
                    ).font(.headline)
                    Text(verbatim: request.draft.source.edit.source.lastPathComponent).lineLimit(1).foregroundStyle(
                        Color.muted)
                }
                Spacer()
                Button(L("Back to project")) {
                    let url = request.draft.source.edit.source
                    studio.pendingClip = nil
                    studio.open(url)
                }.buttonStyle(CapsuleButton())
            }.padding(12).background(Color.card, in: .rect(cornerRadius: 12))
        }
    }
}

struct ClipPanel: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(L("Clip sequence"), systemImage: "film.stack").font(.headline)
            Text(L("Reorder clips or replace one. Save as a new project to keep the original intact.")).foregroundStyle(
                Color.muted)
            if editor.guidePending {
                Text(L("Waiting for audio analysis"))
            } else if let current = editor.clipDraft, current.original != editor.project {
                Text(L("The timeline changed. Refresh the clips before combining.")).foregroundStyle(.orange)
                Button(L("Refresh clips")) { editor.clipDraft = nil }.buttonStyle(CapsuleButton())
            } else {
                if let draft = editor.clipDraft {
                    content(draft)
                } else {
                    ProgressView().task { if editor.clipDraft == nil { editor.clipDraft = ClipDraft(editor) } }
                }
            }
            Divider()
            Button {
                studio.saveArchive(editor)
            } label: {
                Label(L("Save project archive…"), systemImage: "archivebox")
            }
            .buttonStyle(CapsuleButton())
            Text(L("Archives include the unedited source, camera, voiceovers, linked artwork and language versions."))
                .font(.callout).foregroundStyle(Color.muted)
        }
    }

    @ViewBuilder private func content(_ draft: ClipDraft) -> some View {
        HStack {
            Menu {
                Button(L("From timeline splits")) { editor.clipDraft = ClipDraft(editor) }
                Button(L("From guide steps")) { editor.clipDraft = ClipDraft(editor, bySteps: true) }
                    .disabled((editor.visibleGuide?.steps.count ?? 0) < 2)
            } label: {
                Label(L("Reset order"), systemImage: "arrow.counterclockwise")
            }
            Button(L("Split here")) { split(draft) }.disabled(splitIndex(draft) == nil)
        }
        LazyVStack(alignment: .leading, spacing: 6) {
            ForEach(Array(draft.clips.enumerated()), id: \.element.id) { index, clip in
                row(clip, index: index, draft: draft)
            }
        }
        HStack {
            Button {
                studio.pickClips(editor, request: .init(draft: draft, index: nil))
            } label: {
                Label(L("Add clips…"), systemImage: "plus")
            }
            Button {
                studio.beginClip(.init(draft: draft, index: nil))
            } label: {
                Label(L("Record clip"), systemImage: "record.circle")
            }
        }.buttonStyle(CapsuleButton())
        if draft.clips.contains(where: \.isReplacement) {
            Text(L("Review new frames, captions, masks and translations after replacing footage.")).font(.callout)
                .foregroundStyle(.orange)
        }
        Button {
            editor.pause()
            studio.runJob(L("Combining clips")) { try await studio.makeSequence(draft) }
        } label: {
            Label(L("Create new project"), systemImage: "square.stack.3d.up")
        }
        .buttonStyle(CapsuleButton(fill: .highlight, large: true)).disabled(draft.clips.isEmpty)
    }

    private func splitIndex(_ draft: ClipDraft) -> Int? {
        draft.clips.firstIndex {
            !$0.isReplacement && $0.project.edit.source == editor.edit.source
                && $0.range.start + 0.04 < editor.sourceTime && editor.sourceTime < $0.range.end - 0.04
        }
    }

    private func split(_ draft: ClipDraft) {
        guard let index = splitIndex(draft) else { return }
        let clip = draft.clips[index]
        var next = draft
        let pieces = [
            ProjectClip(clip.project, range: .init(start: clip.range.start, end: editor.sourceTime)),
            ProjectClip(clip.project, range: .init(start: editor.sourceTime, end: clip.range.end)),
        ]
        next.clips.replaceSubrange(index...index, with: pieces)
        editor.clipDraft = next
    }

    private func row(_ clip: ProjectClip, index: Int, draft: ClipDraft) -> some View {
        HStack(spacing: 9) {
            ClipStill(clip: clip, terms: editor.guideTerms)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: "\(index+1)  " + clip.project.edit.source.deletingPathExtension().lastPathComponent)
                    .font(.callout.weight(.medium)).lineLimit(1).truncationMode(.middle)
                Text(verbatim: clockText(clip.range.start) + " – " + clockText(clip.range.end))
                    .font(.caption.monospacedDigit()).foregroundStyle(Color.muted)
            }.frame(maxWidth: .infinity, alignment: .leading)
            if clip.isReplacement { Image(systemName: "arrow.triangle.2.circlepath").foregroundStyle(.orange) }
            Menu {
                Button(L("Move up")) { swap(draft, index, index - 1) }.disabled(index == 0)
                Button(L("Move down")) { swap(draft, index, index + 1) }.disabled(index + 1 >= draft.clips.count)
                Button(L("Go to clip")) { editor.seek(editor.edit.outputTime(at: clip.range.start)) }
                    .disabled(clip.project.edit.source != editor.edit.source)
                Divider()
                Button(L("Replace with movie…")) {
                    studio.pickClips(editor, request: .init(draft: draft, index: index))
                }
                Button(L("Record again")) { studio.beginClip(.init(draft: draft, index: index)) }
                Button(L("Remove clip"), role: .destructive) {
                    var next = draft
                    next.clips.remove(at: index)
                    editor.clipDraft = next
                }.disabled(draft.clips.count <= 1)
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel(L("Clip actions"))
        }.padding(8).background(Color.card, in: .rect(cornerRadius: 10))
    }

    private func swap(_ draft: ClipDraft, _ a: Int, _ b: Int) {
        var next = draft
        next.clips.swapAt(a, b)
        editor.clipDraft = next
    }
}

private struct ClipStill: View {
    let clip: ProjectClip
    let terms: [String]
    @State private var picture: NSImage?
    var body: some View {
        ZStack {
            Color.shell
            if let picture {
                Image(nsImage: picture).resizable().scaledToFit()
            } else {
                Image(systemName: "film").foregroundStyle(Color.muted)
            }
        }.frame(width: 64, height: 40).clipShape(.rect(cornerRadius: 5))
            .task(id: terms) {
                picture = nil
                let edit = clip.project.timeline(pauses: [])
                let a = edit.outputTime(at: clip.range.start)
                let b = edit.outputTime(at: clip.range.end)
                guard b > a else { return }
                let step = GuideStep(time: edit.sourceTime(at: (a + b) / 2), text: "")
                guard let data = try? await GuideFrames(edit: edit, edge: 150, terms: terms).png(for: step),
                    !Task.isCancelled
                else { return }
                picture = NSImage(data: data)
            }
    }
}
