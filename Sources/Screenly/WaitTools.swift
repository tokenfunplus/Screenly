import ScreenlyCore
import SwiftUI

struct WaitTools: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor
    @State private var snapshot: Edit?
    @State private var spans = [TimeSpan]()
    @State private var enabled = Set<Int>()

    var body: some View {
        Button {
            analyze()
        } label: {
            Label(L("Analyze waits"), systemImage: "forward.end")
        }.disabled(editor.loadingAudio || editor.analysis == nil).buttonStyle(CapsuleButton())
        if let snapshot, snapshot == editor.edit {
            if spans.isEmpty {
                Text(L("No quiet waits found")).font(.callout).foregroundStyle(Color.muted)
            } else {
                let saved = enabled.reduce(0.0) { $0 + spans[$1].duration * 0.75 }
                Text(localizedFormat("%d waits · %@ saved", enabled.count, clockText(saved))).font(.headline)
                LazyVStack(alignment: .leading) {
                    ForEach(spans.indices, id: \.self) { i in
                        let start = snapshot.outputTime(at: spans[i].start)
                        let end = snapshot.outputTime(at: spans[i].end)
                        HStack {
                            Toggle(
                                L("Speed up quiet waits"),
                                isOn: Binding(
                                    get: { enabled.contains(i) },
                                    set: { on in if on { enabled.insert(i) } else { enabled.remove(i) } })
                            )
                            .toggleStyle(.checkbox).labelsHidden()
                            Button {
                                editor.pause()
                                editor.selection = spans[i]
                                editor.seek(start)
                            } label: {
                                Text(verbatim: clockText(start) + " – " + clockText(end)).monospacedDigit()
                            }.buttonStyle(.plain).foregroundStyle(Color.lavender)
                        }
                    }
                }
                Button(L("Apply 4× speed")) {
                    guard editor.edit == snapshot else { return }
                    editor.pause()
                    var result = editor.project
                    for i in enabled.sorted() { result.edit.setRate(4, in: spans[i]) }
                    editor.project = result
                    editor.selection = nil
                    self.snapshot = nil
                }.disabled(enabled.isEmpty).buttonStyle(CapsuleButton())
            }
        }
    }

    private func analyze() {
        guard let audio = editor.analysis else { return }
        editor.pause()
        let edit = editor.edit
        studio.runJob(L("Analyze waits")) {
            let reader = FrameReview(url: edit.source, edge: 320)
            let found = try await reader.waits(in: edit, audio: audio) { ratio in
                Task { @MainActor in studio.fraction = ratio }
            }
            try Task.checkCancellation()
            guard edit == editor.edit else { throw CreativeIssue.missing }
            spans = found
            enabled = Set(found.indices)
            snapshot = edit
        }
    }
}
