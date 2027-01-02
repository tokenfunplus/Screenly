import AppKit
import ScreenlyCore
import SwiftUI

extension Color {
    init(rgb: UInt32) {
        self.init(
            .sRGB, red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
            blue: Double(rgb & 255) / 255)
    }
    static let shell = Color(rgb: 0x151519)
    static let card = Color(rgb: 0x202025)
    static let hairline = Color.white.opacity(0.10)
    static let lavender = Color(rgb: 0xB8ABFF)
    static let highlight = Color(rgb: 0x846AF4)
    static let muted = Color(rgb: 0xAAA8B6)
    static let record = Color(rgb: 0xF15C60)
}

struct CapsuleButton: ButtonStyle {
    var fill: Color = Color.white.opacity(0.07)
    var large = false
    @Environment(\.isEnabled) var enabled
    @State private var hover = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: large ? 15 : 13, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, large ? 17 : 12)
            .frame(maxWidth: large ? .infinity : nil, minHeight: large ? 45 : 32)
            .background(fill, in: RoundedRectangle(cornerRadius: large ? 12 : 9))
            .overlay {
                RoundedRectangle(cornerRadius: large ? 12 : 9)
                    .strokeBorder(.white.opacity(hover ? 0.22 : 0.08))
            }
            .brightness(configuration.isPressed ? -0.1 : hover ? 0.055 : 0)
            .opacity(enabled ? 1 : 0.43)
            .contentShape(Rectangle())
            .onHover { hover = $0 }
    }
}

struct BrandMark: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(
                    LinearGradient(
                        colors: [.lavender, .highlight, Color(rgb: 0x5634DB)],
                        startPoint: .topLeading, endPoint: .bottomTrailing))
            Image(systemName: "viewfinder").font(.system(size: 20, weight: .medium))
            Circle().fill(.white).frame(width: 9, height: 9)
        }.frame(width: 30, height: 30)
    }
}

private struct WindowDragGestureArea: View {
    var body: some View {
        Color.clear.contentShape(Rectangle()).gesture(WindowDragGesture())
    }
}

private struct WindowReader: NSViewRepresentable {
    let studio: Studio
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { studio.window = view.window }
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {}
}

struct Workspace: View {
    @ObservedObject var studio: Studio
    @State private var library = false
    @State private var targeted = false
    @AppStorage("interfaceLanguage") private var language = "system"

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                header
                Rectangle().fill(Color.hairline).frame(height: 1)
                if studio.phase != .idle {
                    recording
                } else if let editor = studio.editor {
                    Group {
                        switch studio.tutorial {
                        case .choice: TutorialChoice(studio: studio, editor: editor)
                        case .video: EditingRoom(studio: studio, editor: editor, cove: studio.cove)
                        case .illustrated: GuideRoom(studio: studio, editor: editor, cove: studio.cove)
                        }
                    }.id(ObjectIdentifier(editor))
                        .overlay(alignment: .bottom) {
                            if let url = studio.exported {
                                HStack(spacing: 15) {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.mint)
                                    Text(L("Export complete"))
                                    Button(L("Show in Finder")) {
                                        NSWorkspace.shared.activateFileViewerSelecting([url])
                                    }
                                    Button {
                                        studio.exported = nil
                                    } label: {
                                        Image(systemName: "xmark").accessibilityLabel(L("Close"))
                                    }.buttonStyle(.plain)
                                }.padding(12).background(.thickMaterial, in: .rect(cornerRadius: 12))
                                    .shadow(radius: 10).padding(14)
                            }
                        }
                } else {
                    RecorderView(studio: studio)
                }
            }
            .disabled(studio.running)
            if studio.running && studio.panel == nil { JobView(studio: studio) }
            if targeted {
                RoundedRectangle(cornerRadius: 16).fill(Color.highlight.opacity(0.17))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.lavender, lineWidth: 3))
                    .allowsHitTesting(false)
            }
        }
        .id(language)
        .environment(\.locale, Locale(identifier: InterfaceLanguage.current.resolved))
        .ignoresSafeArea(.container, edges: .top)
        .background(Color.shell.ignoresSafeArea())
        .background(WindowReader(studio: studio))
        .tint(.highlight)
        .dropDestination(for: URL.self) { urls, _ in
            guard studio.canNavigate, let url = urls.first, url.isFileURL else { return false }
            studio.open(url)
            return true
        } isTargeted: {
            targeted = $0
        }
        .sheet(isPresented: $library) {
            ProjectLibrary(studio: studio).preferredColorScheme(.dark).tint(.highlight)
        }
        .sheet(item: $studio.panel) { choice in
            Group {
                switch choice {
                case .source: SourcePanel(studio: studio)
                case .cove: ConnectionPanel(studio: studio, cove: studio.cove)
                case .guideExport:
                    if let editor = studio.editor { GuideExportPanel(studio: studio, editor: editor) }
                case .export:
                    if let editor = studio.editor { ExportPanel(studio: studio, editor: editor) }
                }
            }
            .interactiveDismissDisabled(studio.running)
            .preferredColorScheme(.dark)
            .tint(.highlight)
            .studioError(studio, inSheet: true)
        }
        .studioError(studio, inSheet: false)
    }

    private var header: some View {
        HStack(spacing: 12) {
            BrandMark()
            Text("Screenly").font(.system(size: 19, weight: .semibold, design: .rounded))
            if let editor = studio.editor {
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                Text(editor.project.edit.source.deletingPathExtension().lastPathComponent)
                    .font(.body.weight(.medium)).lineLimit(1).truncationMode(.middle)
            }
            Spacer()
            if studio.phase == .idle {
                Button {
                    library = true
                } label: {
                    Image(systemName: "rectangle.stack").accessibilityLabel(L("Project library"))
                }.buttonStyle(CapsuleButton()).help(L("Project library"))
                Menu {
                    Picker(L("Language"), selection: $language) {
                        ForEach(InterfaceLanguage.allCases, id: \.rawValue) { option in
                            Text(verbatim: option.displayName).tag(option.rawValue)
                        }
                    }.pickerStyle(.inline)
                } label: {
                    Label(L("Language"), systemImage: "globe").labelStyle(.iconOnly)
                }
                .menuStyle(.borderlessButton).fixedSize().help(L("Language"))
                .accessibilityLabel(L("Language"))
                if studio.editor != nil {
                    Button {
                        studio.home()
                    } label: {
                        Label(L("New recording"), systemImage: "plus")
                    }
                } else {
                    Button {
                        studio.chooseVideo()
                    } label: {
                        Label(L("Open movie"), systemImage: "folder")
                    }
                }
                CoveButton(studio: studio, cove: studio.cove)
                if studio.editor != nil && studio.tutorial != .choice {
                    Button {
                        studio.selectTutorial(studio.tutorial == .video ? .illustrated : .video)
                    } label: {
                        if studio.tutorial == .video {
                            Label(L("Illustrated guide"), systemImage: "doc.richtext")
                        } else {
                            Label(L("Video tutorial"), systemImage: "film")
                        }
                    }
                    Button {
                        studio.present(.export)
                    } label: {
                        Label(L("Export"), systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(CapsuleButton(fill: .highlight))
                }
            }
        }
        .buttonStyle(CapsuleButton())
        .padding(.leading, 88).padding(.trailing, 20).frame(height: 64)
        .background(WindowDragGestureArea())
    }

    private var recording: some View {
        RecordingControls(studio: studio)
    }
}

extension View {
    fileprivate func studioError(_ studio: Studio, inSheet: Bool) -> some View {
        alert(
            "Screenly",
            isPresented: Binding(
                get: { studio.issue != nil && (studio.panel != nil) == inSheet },
                set: { if !$0 { studio.issue = nil } }
            )
        ) {
            Button(L("OK")) { studio.issue = nil }
        } message: {
            Text(L(studio.issue ?? ""))
        }
    }
}

struct JobView: View {
    @ObservedObject var studio: Studio
    var body: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 18) {
                if let progress = studio.fraction {
                    ProgressView(value: min(1, max(0, progress)))
                    Text("\(Int(progress * 100))%").monospacedDigit()
                } else {
                    ProgressView().controlSize(.small)
                }
                Text(L(studio.operation ?? "")).font(.headline)
                Button(L("Cancel")) { studio.cancel() }.keyboardShortcut(.cancelAction)
            }
            .frame(width: 235).padding(32)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        }
    }
}

struct CoveButton: View {
    @ObservedObject var studio: Studio
    @ObservedObject var cove: CoveSession
    var body: some View {
        Button {
            studio.present(.cove)
        } label: {
            HStack(spacing: 7) {
                if cove.connected {
                    Circle().fill(cove.disconnectPending ? .orange : .mint).frame(width: 7)
                } else {
                    Image(systemName: "sparkles").foregroundStyle(Color.lavender)
                }
                Text(cove.connected ? "Cove" : L("Connect Cove"))
            }
        }
    }
}
