import ScreenlyCore
import SwiftUI

struct StudioCanvas: View {
    @ObservedObject var studio: Studio
    @ObservedObject var editor: Editor

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button {
                    editor.showSteps.toggle()
                } label: {
                    Image(systemName: "sidebar.left").foregroundStyle(editor.showSteps ? Color.lavender : .muted)
                }.help(L("Steps")).accessibilityLabel(L("Steps"))
                Picker(L("Output"), selection: Binding(get: { studio.tutorial }, set: { studio.selectTutorial($0) })) {
                    Label(L("Video"), systemImage: "film").tag(TutorialMode.video)
                    Label(L("Illustrated guide"), systemImage: "doc.richtext").tag(TutorialMode.illustrated)
                    Label(L("Interactive demo"), systemImage: "cursorarrow.click").tag(TutorialMode.interactive)
                }.labelsHidden().pickerStyle(.segmented).fixedSize()
                Spacer(minLength: 0)
                Button {
                    studio.present(.automation)
                } label: {
                    Label(L("Auto tutorial"), systemImage: "wand.and.stars")
                }
                .disabled(editor.guidePending)
                Button {
                    studio.present(.languages)
                } label: {
                    Label(L("Versions"), systemImage: "globe")
                }
                Button {
                    studio.present(.quality)
                } label: {
                    Label(L("Quality check"), systemImage: "checkmark.seal")
                }
                if studio.tutorial == .video {
                    Button {
                        editor.showInspector.toggle()
                    } label: {
                        Image(systemName: "sidebar.right").foregroundStyle(
                            editor.showInspector ? Color.lavender : .muted)
                    }.help(L("Inspector")).accessibilityLabel(L("Inspector"))
                }
            }.buttonStyle(.plain).padding(.horizontal, 18).frame(height: 49)
                .background(Color.card)
            Divider()
            HSplitView {
                if editor.showSteps {
                    GuideSidebar(studio: studio, editor: editor).frame(minWidth: 205, idealWidth: 236, maxWidth: 290)
                }
                if studio.tutorial == .video {
                    EditingRoom(studio: studio, editor: editor, cove: studio.cove)
                } else {
                    GuideRoom(studio: studio, editor: editor, cove: studio.cove)
                }
            }
        }
    }
}

struct CommandPalette: View {
    @ObservedObject var studio: Studio
    @State private var query = ""
    @State private var index = 0
    @FocusState private var focused: Bool
    private struct Command {
        var name: String
        var icon: String
        var run: () -> Void
        init(_ name: String, _ icon: String, _ run: @escaping () -> Void) {
            self.name = L(name)
            self.icon = icon
            self.run = run
        }
    }
    private var results: [Command] {
        var list = [
            Command("Home", "house") { studio.library() },
            Command("New recording", "record.circle") { studio.home() },
            Command("Open movie", "film") { studio.chooseVideo() },
            Command("Open project folder", "folder") { studio.openArchive() },
            Command("Export queue", "tray.full") { studio.present(.queue) },
            Command("Connect Cove", "sparkles") { studio.present(.cove) },
        ]
        if let editor = studio.editor {
            list += [
                Command("Auto tutorial", "wand.and.stars") { studio.present(.automation) },
                Command("Video tutorial", "film") { studio.selectTutorial(.video) },
                Command("Illustrated guide", "doc.richtext") { studio.selectTutorial(.illustrated) },
                Command("Interactive demo", "cursorarrow.click") { studio.selectTutorial(.interactive) },
                Command("Versions", "globe") { studio.present(.languages) },
                Command("Quality check", "checkmark.seal") { studio.present(.quality) },
                Command("Pack project", "shippingbox") { studio.saveArchive(editor) },
            ]
            if studio.tutorial != .choice {
                list.append(Command("Export", "square.and.arrow.up") { studio.present(.export) })
            }
            for (i, name) in EditingRoom.inspectorNames.enumerated() {
                list.append(
                    Command(name, EditingRoom.icons[i]) {
                        studio.selectTutorial(.video)
                        editor.showInspector = true
                        editor.tab = i
                    })
            }
        }
        return list.filter { query.isEmpty || $0.name.localizedStandardContains(query) }
    }
    private func invoke(_ item: Command) {
        studio.panel = nil
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(240))
            if studio.canNavigate { item.run() }
        }
    }
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "magnifyingglass")
                TextField(L("Search commands"), text: $query).font(.title3).textFieldStyle(.plain).focused($focused)
                    .onSubmit { if results.indices.contains(index) { invoke(results[index]) } }
                Button(L("Close")) { studio.panel = nil }.keyboardShortcut(.cancelAction)
            }
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 3) {
                        ForEach(Array(results.enumerated()), id: \.offset) { n, item in
                            Button {
                                invoke(item)
                            } label: {
                                HStack {
                                    Image(systemName: item.icon).frame(width: 22)
                                    Text(verbatim: item.name)
                                    Spacer()
                                    if n == index { Image(systemName: "return") }
                                }.padding(9).background(
                                    n == index ? Color.highlight.opacity(0.19) : .clear, in: .rect(cornerRadius: 7))
                            }.buttonStyle(.plain).id(n)
                        }
                    }
                }.onChange(of: index) { _, i in proxy.scrollTo(i) }
            }
        }.padding(18).frame(width: 484, height: 402).onAppear { focused = true }
            .onChange(of: query) { _, _ in index = 0 }
            .onMoveCommand { d in
                if d == .up { index = max(0, index - 1) }
                if d == .down { index = max(0, min(results.count - 1, index + 1)) }
            }
    }
}
