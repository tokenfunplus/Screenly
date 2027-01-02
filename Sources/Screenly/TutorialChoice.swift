import ScreenlyCore
import SwiftUI

struct TutorialChoice: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor

    var body: some View {
        VStack(spacing: 16) {
            Label(L("Recording saved"), systemImage: "checkmark.circle.fill")
                .foregroundStyle(Color.adaptive(0x00715B, 0x63E5BD)).font(.headline)
            Text(L("What would you like to create?"))
                .font(.system(size: 29, weight: .semibold, design: .rounded))
            Text(verbatim: editor.edit.source.lastPathComponent + "  ·  " + clockText(editor.duration))
                .foregroundStyle(Color.muted).lineLimit(1).truncationMode(.middle)
            HStack(alignment: .top, spacing: 16) {
                option(
                    .video, title: L("Video tutorial"),
                    detail: L("Edit the timeline, add captions and export a movie."), icon: "play.rectangle.fill",
                    formats: "MP4  ·  GIF  ·  SRT")
                option(
                    .illustrated, title: L("Illustrated guide"),
                    detail: L("Turn clicks and markers into editable steps with screenshots."), icon: "doc.richtext",
                    formats: "Markdown  ·  PNG  ·  PDF")
                option(
                    .interactive, title: L("Interactive demo"),
                    detail: L("Connect screenshots with hotspots and branching paths."), icon: "cursorarrow.click",
                    formats: L("Offline SVG"))
            }.padding(.vertical, 15)
            Label(
                L("Switch formats at any time. Your recording stays intact."),
                systemImage: "arrow.left.arrow.right"
            )
            .foregroundStyle(Color.muted)
        }
        .padding(.horizontal, 28).frame(maxWidth: 1020)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func option(_ mode: TutorialMode, title: String, detail: String, icon: String, formats: String) -> some View
    {
        let tint: Color =
            switch mode {
            case .choice, .video: .lavender
            case .illustrated: .adaptive(0x00715B, 0x63E5BD)
            case .interactive: .adaptive(0x314DAA, 0x90B6FF)
            }
        return Button {
            studio.selectTutorial(mode)
        } label: {
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    Image(systemName: icon).font(.system(size: 30, weight: .medium))
                        .frame(width: 60, height: 60).background(tint.opacity(0.1), in: .rect(cornerRadius: 16))
                    Spacer()
                    Image(systemName: "arrow.up.right").font(.title3)
                }.foregroundStyle(tint)
                Text(title).font(.system(size: 20, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                Text(detail).foregroundStyle(Color.muted).font(.body).lineLimit(3)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .topLeading)
                Divider()
                Text(verbatim: formats).font(.callout.monospaced()).foregroundStyle(tint)
            }
            .padding(20).frame(maxWidth: .infinity, alignment: .leading)
        }.buttonStyle(CapsuleButton(fill: .card))
            .accessibilityLabel(title).accessibilityHint(detail)
    }
}

struct GuideExportPanel: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(L(studio.tutorial == .interactive ? "Export interactive demo" : "Export illustrated guide")).font(
                .title2.bold())
            if let guide = editor.visibleGuide {
                Text(verbatim: guide.title).font(.headline).lineLimit(2)
                Text(localizedFormat("%d steps", guide.steps.count)).foregroundStyle(Color.lavender)
            }
            Text(
                L(
                    studio.tutorial == .interactive
                        ? "Save one offline SVG file. Open it in a browser to follow hotspots or play all steps."
                        : "Choose a destination folder. Markdown includes a README and PNG images. PDF embeds each screenshot."
                ))
            Label(
                L("Inspect every screenshot and instruction before sharing. Automatic blur can miss details."),
                systemImage: "checkmark.shield"
            ).foregroundStyle(Color.muted)
            if let warning = editor.guideWarning {
                Text(warning).foregroundStyle(.orange)
            }
            HStack {
                Button(L("Cancel")) { studio.panel = nil }.keyboardShortcut(.cancelAction)
                Spacer()
                if studio.tutorial == .interactive {
                    Button(L("Save SVG…")) { studio.exportGuide(editor, format: .interactive) }
                        .buttonStyle(CapsuleButton(fill: .highlight)).disabled(editor.guideWarning != nil)
                } else {
                    Button("Markdown…") { studio.exportGuide(editor, format: .markdown) }
                        .disabled(editor.guideWarning != nil)
                    Button("PDF…") { studio.exportGuide(editor, format: .pdf) }
                        .buttonStyle(CapsuleButton(fill: .highlight)).disabled(editor.guideWarning != nil)
                }
            }
        }
        .buttonStyle(CapsuleButton()).padding(26).frame(width: 500)
    }
}
