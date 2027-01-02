import AppKit
import ScreenlyCore
import SwiftUI

extension Studio {
    func saveArchive(_ editor: Editor) {
        guard canNavigate, self.editor === editor, let window else { return }
        editor.pause()
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = L("Save project archive…")
        panel.message = L(
            "Archives include the unedited source, camera, voiceovers, linked artwork and language versions.")
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let directory = panel.url, let self, self.editor === editor else { return }
            let snapshot = editor.project
            let name = String(snapshot.edit.source.deletingPathExtension().lastPathComponent.prefix(36))
            let output = directory.appending(
                path: name + " " + String(UUID().uuidString.prefix(6)) + ".screenly", directoryHint: .isDirectory)
            self.runJob(L("Saving project archive")) {
                try await ProjectArchive.write(snapshot, to: output)
                self.exported = output
            }
        }
    }

    func openArchive() {
        guard canNavigate, let window else { return }
        editor?.pause()
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.prompt = L("Restore archive")
        panel.message = L("Choose a .screenly folder. Screenly creates a new copy in Movies.")
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let folder = panel.url, let self else { return }
            self.runJob(L("Restoring archive")) {
                let project = try await ProjectArchive.restore(from: folder, into: Self.recordings())
                try self.installProject(project, newRecording: false)
            }
        }
    }
}

struct RecoveryPanel: View {
    @ObservedObject var studio: Studio
    @State private var recordings = [RecoverableRecording]()
    @State private var index = 0

    var body: some View {
        VStack(spacing: 0) {
            if recordings.indices.contains(index) {
                let item = recordings[index]
                HStack(spacing: 14) {
                    Image(systemName: "film.stack").font(.title2).foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(L("Interrupted recording")).font(.headline)
                        Text(
                            verbatim: item.id.lastPathComponent == "Finalized.json"
                                ? item.folder.deletingPathExtension().lastPathComponent : item.id.lastPathComponent
                        )
                        .lineLimit(1).truncationMode(.middle)
                        Text(localizedFormat("%d takes · Original files are kept", item.count)).foregroundStyle(
                            Color.muted
                        ).font(.callout)
                    }
                    Spacer()
                    if recordings.count > 1 {
                        Button {
                            index = (index + 1) % recordings.count
                        } label: {
                            Text(verbatim: "\(index+1) / \(recordings.count) ›")
                        }
                        .help(L("Next recording"))
                    }
                    Button(L("Recover")) { recover(item, screenOnly: false) }
                        .buttonStyle(CapsuleButton(fill: .highlight))
                    Menu {
                        Button(L("Recover screen only")) { recover(item, screenOnly: true) }
                        Button(L("Show in Finder")) { NSWorkspace.shared.open(item.folder) }
                        Button(L("Hide until next launch")) { remove(item) }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .fixedSize().menuIndicator(.hidden).accessibilityLabel(L("Recovery options"))
                }.padding(14).background(Color.card, in: .rect(cornerRadius: 12))
            }
        }.task {
            guard let root = try? Studio.recordings() else { return }
            let skipped = Self.hidden
            let found = (try? await RecoverableRecording.discover(in: root)) ?? []
            recordings = found.filter { !skipped.contains($0.id) }
            index = 0
        }
    }

    private static var hidden = Set<URL>()
    private func remove(_ item: RecoverableRecording) {
        Self.hidden.insert(item.id)
        recordings.removeAll { $0.id == item.id }
        index = 0
    }
    private func recover(_ item: RecoverableRecording, screenOnly: Bool) {
        guard studio.canNavigate else { return }
        studio.runJob(L("Recovering recording")) {
            let result = try await item.recover(into: Studio.recordings(), screenOnly: screenOnly)
            try studio.installProject(result, newRecording: false)
            remove(item)
        }
    }
}
