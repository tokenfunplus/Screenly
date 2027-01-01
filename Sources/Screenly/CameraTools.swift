import ScreenlyCore
import SwiftUI

struct CameraTools: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor
    @ObservedObject var cove: CoveSession
    @State private var useModel = true
    @State private var result: String?
    private var available: Bool { cove.connected && !studio.languageModel.isEmpty }
    var body: some View {
        Label(L("Smart camera"), systemImage: "viewfinder").font(.headline)
        Text(L("Follow clicks, focus and visual changes. Keep manual keyframes."))
            .foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
        if available {
            Toggle(L("Let Cove choose actions and timing from captions"), isOn: $useModel)
        }
        Button(L("Plan camera moves")) {
            editor.pause()
            result = nil
            let source = editor.edit
            let refine = available && useModel
            studio.runJob(L("Planning camera moves")) {
                var plan = try await FrameReview(url: source.source, edge: 320).cameraPlan(edit: source) {
                    [weak studio] value in
                    Task { @MainActor in studio?.fraction = value }
                }
                var fallback = false
                if refine && plan.count > 0 {
                    studio.fraction = nil
                    do {
                        let reply = try await cove.write(plan.prompt(edit: source), modelID: studio.languageModel)
                        plan = try plan.selecting(reply)
                    } catch {
                        try Task.checkCancellation()
                        fallback = true
                    }
                }
                try Task.checkCancellation()
                guard source == editor.edit else { throw CreativeIssue.missing }
                let frames = plan.keyframes(edit: source)
                let count = frames.filter { $0.directed == true }.count
                guard count > 0 else {
                    result = L("No new camera moves found.")
                    return
                }
                editor.project.edit.keyframes = frames
                result = localizedFormat("Added %d camera keyframes", count)
                if fallback { result = (result ?? "") + " · " + L("Used local motion analysis.") }
                if let first = frames.first(where: { $0.directed == true }) {
                    editor.seek(source.outputTime(at: first.time))
                }
            }
        }.buttonStyle(CapsuleButton()).disabled(editor.loadingAudio)
        if let result { Text(result).foregroundStyle(Color.muted) }
        if (editor.edit.keyframes ?? []).contains(where: { $0.directed == true }) {
            Button(L("Remove generated moves")) {
                editor.project.edit.keyframes?.removeAll { $0.directed == true }
                result = nil
            }.buttonStyle(.link)
        }
    }
}
