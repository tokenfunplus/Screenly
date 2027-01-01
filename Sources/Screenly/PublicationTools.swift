import AppKit
import ScreenlyCore
import SwiftUI
import UniformTypeIdentifiers

struct PublicationTools: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor
    @ObservedObject var cove: CoveSession
    @State private var format = Publication.youtube
    @State private var imageModel = ""
    @State private var brief = ""
    @State private var artwork: Data?
    private var model: String {
        cove.images.contains(where: { $0.id == imageModel }) ? imageModel : cove.images.first?.id ?? ""
    }

    var body: some View {
        Label(L("Publishing drafts"), systemImage: "doc.richtext").font(.headline)
        Picker(L("Format"), selection: $format) {
            ForEach(Publication.allCases, id: \.self) { Text(L($0.rawValue)).tag($0) }
        }
        Text(L("Drafts stay in your project. Nothing is posted.")).foregroundStyle(Color.muted)
        Button(L("Write draft")) {
            editor.pause()
            studio.runJob(L("Writing with Cove")) {
                let prompt = try format.prompt(edit: editor.edit)
                let draft = try await cove.write(prompt, modelID: studio.languageModel)
                try Task.checkCancellation()
                if format == .cover { brief = String(draft.prefix(500)) }
                var saved = editor.project.publicationDrafts ?? [:]
                saved[format.rawValue] = draft
                editor.project.publicationDrafts = saved
            }
        }.buttonStyle(CapsuleButton()).disabled(
            !cove.connected || studio.languageModel.isEmpty || editor.edit.captions.isEmpty)
        if let draft = editor.project.publicationDrafts?[format.rawValue] {
            Text(verbatim: draft).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            Button(L("Copy draft")) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(draft, forType: .string)
            }.buttonStyle(CapsuleButton())
        }
        if format == .cover {
            cover
        }
    }

    @ViewBuilder private var cover: some View {
        if model.isEmpty {
            Text(L("Enable image generation and install an image model in Cove.")).foregroundStyle(Color.muted)
        } else {
            Picker(L("Image model"), selection: Binding(get: { model }, set: { imageModel = $0 })) {
                ForEach(cove.images) { Text(verbatim: $0.name).tag($0.id) }
            }
            TextField(L("Describe the cover"), text: $brief, axis: .vertical)
                .lineLimit(3...8).onAppear {
                    if brief.isEmpty {
                        brief = String((editor.project.publicationDrafts?[format.rawValue] ?? "").prefix(500))
                    }
                }
            Button(L("Generate cover")) {
                editor.pause()
                studio.runJob(L("Generating a cover")) {
                    artwork = try await cove.cover(brief, modelID: model)
                }
            }.buttonStyle(CapsuleButton()).disabled(brief.isEmpty)
            if let artwork, let image = NSImage(data: artwork) {
                Image(nsImage: image).resizable().scaledToFit().clipShape(.rect(cornerRadius: 10))
                Button(L("Save cover")) {
                    let panel = NSSavePanel()
                    panel.allowedContentTypes = [.png]
                    panel.nameFieldStringValue = "Screenly-Cover.png"
                    guard panel.runModal() == .OK, let url = panel.url else { return }
                    do {
                        guard url.standardizedFileURL != editor.project.edit.source.standardizedFileURL,
                            let png = NSBitmapImageRep(data: artwork)?.representation(using: .png, properties: [:])
                        else { throw CreativeIssue.invalid }
                        try png.write(to: url, options: .atomic)
                    } catch { studio.issue = error.localizedDescription }
                }.buttonStyle(CapsuleButton())
            }
        }
    }
}
