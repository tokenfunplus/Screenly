import AppKit
import ScreenlyCore
import SwiftUI

@main
struct ScreenlyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        Window("Screenly", id: "studio") {
            Workspace(studio: delegate.studio)
                .frame(minWidth: 1050, minHeight: 720)

        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1330, height: 844)
        .commands {
            CommandGroup(replacing: .newItem) {
                FileCommands(studio: delegate.studio)
            }
        }
    }
}

struct FileCommands: View {
    @AppStorage("interfaceLanguage") private var language = "system"
    private var strings: InterfaceLanguage { InterfaceLanguage(rawValue: language) ?? .system }
    @ObservedObject var studio: Studio
    var body: some View {
        Button(strings.string("Home")) { studio.library() }
            .keyboardShortcut("1").disabled(!studio.canNavigate)
        Button(strings.string("Commands")) { studio.present(.commands) }
            .keyboardShortcut("k").disabled(!studio.canNavigate)
        Button(strings.string("New Recording")) { studio.home() }
            .keyboardShortcut("n").disabled(!studio.canNavigate)
        Button(strings.string("Open Movie…")) { studio.chooseVideo() }
            .keyboardShortcut("o").disabled(!studio.canNavigate)
        Button(strings.string("Stop Recording")) { studio.stopRecording() }
            .keyboardShortcut(".", modifiers: [.command, .shift]).disabled(!studio.recordingActive)
        Button(strings.string("Export…")) { studio.present(.export) }
            .keyboardShortcut("e").disabled(!studio.canNavigate || studio.editor == nil || studio.tutorial == .choice)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let studio = Studio()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        studio.updateRecordingShortcuts()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        studio.reveal()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Recording intentionally hides the studio while the menu bar timer is visible.
        studio.phase == .idle && !studio.running && studio.backgroundJob == nil
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if studio.recordingActive {
            studio.stopRecording()
            return .terminateCancel
        }
        studio.cancelCountIn()
        guard studio.phase == .idle else { return .terminateCancel }
        if studio.running {
            studio.cancel()
            studio.reveal()
            return .terminateCancel
        }
        if studio.backgroundJob != nil {
            studio.queueWorker?.cancel()
            studio.reveal()
            return .terminateCancel
        }
        studio.editor?.save()
        guard studio.cove.connected else { return .terminateNow }
        // AppKit runs a nested loop here. Always return control even if Cove has quit.
        var replied = false
        func finish() {
            guard !replied else { return }
            replied = true
            sender.reply(toApplicationShouldTerminate: true)
        }
        let timeout = Timer(timeInterval: 3, repeats: false) { _ in
            MainActor.assumeIsolated { finish() }
        }
        RunLoop.main.add(timeout, forMode: .common)
        RunLoop.main.add(timeout, forMode: .modalPanel)
        Task {
            try? await studio.cove.disconnect()
            RunLoop.main.perform(inModes: [.common, .modalPanel]) {
                MainActor.assumeIsolated { finish() }
            }
        }
        return .terminateLater
    }
}
