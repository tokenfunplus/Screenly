import AppKit
import ScreenlyCore
import SwiftUI

struct ShareStrip: View {
    @ObservedObject var studio: Studio
    let url: URL
    @State private var copied: URL?

    // Project archives include unedited media. Keep them out of quick sharing.
    private var archive: Bool { url.pathExtension.lowercased() == "screenly" }

    var body: some View {
        HStack(spacing: 10) {
            if archive {
                details
            } else {
                details.contentShape(Rectangle())
                    .onDrag { NSItemProvider(object: url as NSURL) }
                    .help(L("Drag this file to another app"))
                Button {
                    let board = NSPasteboard.general
                    board.clearContents()
                    if board.writeObjects([url as NSURL]) { copied = url }
                } label: {
                    Image(systemName: copied == url ? "checkmark" : "doc.on.doc")
                        .accessibilityLabel(copied == url ? L("File copied") : L("Copy file"))
                }.help(copied == url ? L("File copied") : L("Copy file"))
                ShareLink(item: url) {
                    Label(L("Share…"), systemImage: "square.and.arrow.up")
                }.buttonStyle(CapsuleButton(fill: .highlight))
            }
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([url])
            } label: {
                Image(systemName: "folder").accessibilityLabel(L("Show in Finder"))
            }.help(L("Show in Finder"))
            Button {
                studio.exported = nil
            } label: {
                Image(systemName: "xmark").accessibilityLabel(L("Close"))
            }.buttonStyle(.plain).padding(.horizontal, 5).help(L("Close"))
        }
        .buttonStyle(CapsuleButton())
        .padding(12).frame(maxWidth: 600)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.hairline))
        .shadow(color: .black.opacity(0.18), radius: 18, y: 6)
        .task(id: copied) {
            guard copied != nil else { return }
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            copied = nil
        }
    }

    private var details: some View {
        HStack(spacing: 10) {
            Image(systemName: archive ? "lock.shield.fill" : "checkmark.circle.fill")
                .font(.title2).foregroundStyle(Color.lavender)
                .accessibilityLabel(L("Export complete"))
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: url.lastPathComponent).font(.headline)
                    .lineLimit(1).truncationMode(.middle)
                Text(
                    archive
                        ? L("Archive includes unedited source media.") : L("Check for private content before sharing.")
                )
                .font(.caption).foregroundStyle(Color.muted).lineLimit(2)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
