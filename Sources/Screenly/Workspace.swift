import AppKit
import ScreenlyCore
import SwiftUI

extension Color {
    init(rgb: UInt32) {
        self.init(
            .sRGB, red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
            blue: Double(rgb & 255) / 255)
    }
    static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(
            nsColor: NSColor(name: nil) { appearance in
                let rgb = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
                return NSColor(
                    srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                    blue: CGFloat(rgb & 255) / 255, alpha: 1)
            })
    }
    static let shell = adaptive(0xF5F5F9, 0x151519)
    static let card = adaptive(0xFFFFFF, 0x202025)
    static let surface = adaptive(0xEAEAF1, 0x2B2B32)
    static let hairline = adaptive(0xDADAE4, 0x36363F)
    static let lavender = adaptive(0x593AC4, 0xB8ABFF)
    static let highlight = adaptive(0x6946DC, 0x775CD9)
    static let muted = adaptive(0x606070, 0xB2B1C0)
    static let record = Color(rgb: 0xF15C60)
}

struct CapsuleButton: ButtonStyle {
    var fill: Color = .surface
    var large = false
    @Environment(\.isEnabled) var enabled
    @State private var hover = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: large ? 15 : 13, weight: .semibold))
            .foregroundStyle(fill == Color.surface || fill == Color.card ? Color.primary : Color.white)
            .padding(.horizontal, large ? 17 : 12)
            .frame(maxWidth: large ? .infinity : nil, minHeight: large ? 45 : 32)
            .background(fill, in: RoundedRectangle(cornerRadius: large ? 12 : 9))
            .overlay {
                RoundedRectangle(cornerRadius: large ? 12 : 9)
                    .strokeBorder(Color.primary.opacity(hover ? 0.24 : 0.05))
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
            Image(systemName: "viewfinder").foregroundStyle(.white).font(.system(size: 20, weight: .medium))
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
    @AppStorage("appearance") private var appearance = "system"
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
                        if studio.tutorial == .choice {
                            TutorialChoice(studio: studio, editor: editor)
                        } else {
                            StudioCanvas(studio: studio, editor: editor)
                        }
                    }.id(ObjectIdentifier(editor))
                } else if studio.libraryOpen {
                    ProjectLibrary(studio: studio)
                } else {
                    if studio.pendingClip != nil { PendingClipBanner(studio: studio) }
                    RecorderView(studio: studio)
                }
            }
            .overlay(alignment: .bottom) {
                if let url = studio.exported, studio.phase == .idle {
                    ShareStrip(studio: studio, url: url).padding(12)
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
        .preferredColorScheme(appearance == "system" ? nil : (appearance == "dark" ? .dark : .light))
        .sheet(item: $studio.panel) { choice in
            Group {
                switch choice {
                case .commands: CommandPalette(studio: studio)
                case .queue: QueuePanel(studio: studio)
                case .languages: if let editor = studio.editor { LanguageDesk(studio: studio, editor: editor) }
                case .quality: if let editor = studio.editor { QualityDesk(studio: studio, editor: editor) }
                case .automation: if let editor = studio.editor { AutoTutorial(studio: studio, editor: editor) }
                case .source: SourcePanel(studio: studio)
                case .cove: ConnectionPanel(studio: studio, cove: studio.cove)
                case .guideExport:
                    if let editor = studio.editor { GuideExportPanel(studio: studio, editor: editor) }
                case .export:
                    if let editor = studio.editor { ExportPanel(studio: studio, editor: editor) }
                }
            }
            .interactiveDismissDisabled(studio.running)
            .preferredColorScheme(appearance == "system" ? nil : (appearance == "dark" ? .dark : .light))
            .tint(.highlight)
            .studioError(studio, inSheet: true)
        }
        .studioError(studio, inSheet: false)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                studio.library()
            } label: {
                HStack(spacing: 8) {
                    BrandMark()
                    Text("Screenly").font(.system(size: 18, weight: .semibold, design: .rounded))
                }
            }.buttonStyle(.plain).help(L("Home")).disabled(studio.phase != .idle)
            if let editor = studio.editor {
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                Text(verbatim: editor.project.edit.source.deletingPathExtension().lastPathComponent)
                    .lineLimit(1).truncationMode(.middle).foregroundStyle(Color.muted).frame(
                        maxWidth: 185, alignment: .leading)
            }
            Spacer(minLength: 4)
            if studio.phase == .idle {
                if !studio.deliveries.isEmpty || studio.backgroundJob != nil || studio.deliveryFailure != nil {
                    Button {
                        studio.present(.queue)
                    } label: {
                        if studio.backgroundJob != nil {
                            ProgressView(value: studio.backgroundProgress).frame(width: 64)
                        } else {
                            Label(
                                "\(studio.deliveries.count)",
                                systemImage: studio.deliveryFailure != nil ? "exclamationmark.circle" : "tray.full")
                        }
                    }.help(L("Export queue"))
                }
                Button {
                    studio.present(.commands)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "command")
                        Text("K").font(.caption.weight(.semibold))
                    }
                }.help(L("Commands")).accessibilityLabel(L("Commands"))
                Menu {
                    Picker(L("Language"), selection: $language) {
                        ForEach(InterfaceLanguage.allCases, id: \.rawValue) { language in
                            Text(verbatim: language.displayName).tag(language.rawValue)
                        }
                    }
                    Picker(L("Appearance"), selection: $appearance) {
                        Text(L("System")).tag("system")
                        Text(L("Light")).tag("light")
                        Text(L("Dark")).tag("dark")
                    }
                    Divider()
                    Button(L("Home")) { studio.library() }
                    Button(L("New recording")) { studio.home() }
                    Button(L("Open movie")) { studio.chooseVideo() }
                    Button(L("Open project folder")) { studio.openArchive() }
                    if let editor = studio.editor {
                        Button(L("Pack project")) { studio.saveArchive(editor) }
                    }
                    Button(L("Export queue")) { studio.present(.queue) }
                } label: {
                    Image(systemName: "slider.horizontal.3")
                }
                .menuStyle(.borderlessButton).fixedSize().help(L("Settings"))
                .accessibilityLabel(L("Settings"))
                CoveButton(studio: studio, cove: studio.cove)
                if studio.editor != nil && studio.tutorial != .choice {
                    Button {
                        studio.present(.export)
                    } label: {
                        Label(L("Export"), systemImage: "square.and.arrow.up")
                    }.buttonStyle(CapsuleButton(fill: .highlight))
                }
            }
        }
        .buttonStyle(CapsuleButton())
        .padding(.leading, 83).padding(.trailing, 18).frame(height: 60)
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
