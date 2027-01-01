import AVFoundation
import AppKit
import ScreenlyCore
import SwiftUI
import UniformTypeIdentifiers

enum Panel: String, Identifiable {
    case source, cove, export
    var id: String { rawValue }
}

enum Phase { case idle, preparing, recording, stopping }

@MainActor
final class Studio: NSObject, ObservableObject {
    let recorder = ScreenRecorder()
    let cove = CoveSession()
    weak var window: NSWindow?
    @Published var editor: Editor?
    @Published var phase = Phase.idle
    @Published var mode = CaptureKind.display
    @Published var sources: [CaptureSource] = []
    @Published var selection: CaptureSource?
    @Published var microphone = false
    @Published var systemAudio = true
    @Published var pointerEffects = true
    @Published var panel: Panel?
    @Published var issue: String?
    @Published var operation: String?
    @Published var fraction: Double?
    @Published var speechLanguage: CoveSession.SpeechLanguage = .automatic
    @Published var speechModel = ""
    @Published var languageModel = ""
    @Published var started = Date()
    @Published var exported: URL?
    @Published var recent: URL?
    private var work: Task<Void, Never>?
    private var recordingURL: URL?
    private var statusItem: NSStatusItem?
    private var timer: Timer?

    var running: Bool { operation != nil }
    var canNavigate: Bool { phase == .idle && !running && panel == nil }

    override init() {
        super.init()
        recorder.onInterruption = { [weak self] message in self?.stopRecording(reason: message) }
        if let url = UserDefaults.standard.url(forKey: "recentMovie"),
            FileManager.default.fileExists(atPath: url.path)
        {
            recent = url
        }
    }

    static func recordings() throws -> URL {
        let movies = try FileManager.default.url(
            for: .moviesDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true)
        let folder = movies.appending(path: "Screenly", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    func showFolder() {
        do { NSWorkspace.shared.open(try Self.recordings()) } catch { issue = error.localizedDescription }
    }

    func reveal() {
        NSApp.activate(ignoringOtherApps: true)
        window?.deminiaturize(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    func present(_ sheet: Panel) {
        guard canNavigate else { return }
        editor?.pause()
        panel = sheet
    }

    func runJob(_ title: String, action: @escaping @MainActor () async throws -> Void) {
        guard !running else { return }
        operation = title
        fraction = nil
        work = Task {
            defer {
                operation = nil
                fraction = nil
                work = nil
            }
            do { try await action() } catch is CancellationError {} catch {
                if !Task.isCancelled || cove.disconnectPending { issue = error.localizedDescription }
            }
        }
    }

    func cancel() { work?.cancel() }

    func home() {
        guard canNavigate else { return }
        editor?.close()
        editor = nil
        exported = nil
        sources = []
        selection = nil
    }

    func chooseSource() {
        guard canNavigate else { return }
        runJob(L("Looking for capture sources")) {
            let list = try await self.recorder.sources()
            try Task.checkCancellation()
            let match: CaptureKind = self.mode == .window ? .window : .display
            self.sources = list.filter { $0.kind == match }
            if self.mode == .region, self.sources.count == 1, let display = self.sources.first {
                self.selection = try await self.recorder.selectRegion(on: display)
            } else {
                self.panel = .source
            }
        }
    }

    func select(_ source: CaptureSource) {
        panel = nil
        if mode == .region {
            runJob(L("Drag to select a region")) {
                try await Task.sleep(for: .milliseconds(250))
                self.selection = try await self.recorder.selectRegion(on: source)
            }
        } else {
            selection = source
        }
    }

    func record() {
        guard canNavigate, let selection else { return }
        phase = .preparing
        Task {
            do {
                let date = DateFormatter()
                date.locale = Locale(identifier: "en_US_POSIX")
                date.dateFormat = "yyyy-MM-dd HH.mm.ss"
                let name = "Screenly \(date.string(from: Date()))"
                let url = try Self.recordings().appendingPathComponent(name).appendingPathExtension("mp4")
                try await recorder.start(
                    source: selection, microphone: microphone, systemAudio: systemAudio,
                    pointerEffects: pointerEffects, to: url)
                recordingURL = url
                started = Date()
                phase = .recording
                let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
                item.button?.image = NSImage(
                    systemSymbolName: "stop.circle.fill", accessibilityDescription: L("Stop recording"))
                item.button?.imagePosition = .imageLeading
                item.button?.contentTintColor = .systemRed
                item.button?.target = self
                item.button?.action = #selector(stopFromMenu)
                item.button?.toolTip = L("Stop Screenly recording")
                item.button?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
                statusItem = item
                updateClock()
                timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.updateClock() }
                }
                if item.isVisible { window?.orderOut(nil) }
            } catch {
                phase = .idle
                reveal()
                issue = error.localizedDescription
            }
        }
    }

    private func updateClock() {
        statusItem?.button?.title = " " + clockText(Date().timeIntervalSince(started))
    }

    @objc private func stopFromMenu() { stopRecording() }

    func stopRecording(reason: String? = nil) {
        guard phase == .recording, let url = recordingURL else { return }
        phase = .stopping
        timer?.invalidate()
        if let item = statusItem { NSStatusBar.system.removeStatusItem(item) }
        statusItem = nil
        reveal()
        Task {
            do {
                let track = try await recorder.stop()
                phase = .idle
                open(url, clicks: track.clicks, motion: track.motion)
                if let reason { issue = reason }
            } catch {
                phase = .idle
                issue = error.localizedDescription
            }
            recordingURL = nil
        }
    }

    func chooseVideo() {
        guard canNavigate else { return }
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.movie]
        picker.allowsMultipleSelection = false
        guard let window else { return }
        picker.beginSheetModal(for: window) { [weak self] response in
            if response == .OK, let url = picker.url { self?.open(url) }
        }
    }

    func open(_ url: URL, clicks: [PointerSample] = [], motion: [PointerSample] = []) {
        guard canNavigate, url.isFileURL else { return }
        editor?.pause()
        runJob(L("Opening movie")) {
            let asset = AVURLAsset(url: url)
            let duration = try await asset.load(.duration).seconds
            guard duration.isFinite, duration > 0, try await !asset.loadTracks(withMediaType: .video).isEmpty else {
                throw CocoaError(.fileReadCorruptFile)
            }
            try Task.checkCancellation()
            let file = try Project.file(for: url)
            self.editor?.save()
            let project: Project
            if FileManager.default.fileExists(atPath: file.path) {
                project = try Project.load(from: file, movie: url, duration: duration)
            } else {
                project = Project(edit: Edit(source: url, duration: duration, clicks: clicks, motion: motion))
            }
            self.editor?.close()
            let editor = Editor(project: project, file: file)
            editor.report = { [weak self] message in self?.issue = message }
            self.editor = editor
            self.selection = nil
            self.sources = []
            self.exported = nil
            self.recent = url
            UserDefaults.standard.set(url, forKey: "recentMovie")
            editor.start()
        }
    }

    func updateModels() {
        if !cove.chatModels.contains(where: { $0.id == languageModel }) {
            languageModel = cove.chatModels.first?.id ?? ""
        }
        if !cove.speechModels.contains(where: { $0.id == speechModel }) {
            speechModel = cove.speechModels.first?.id ?? ""
        }
    }

    func transcribe(_ editor: Editor) {
        editor.pause()
        runJob(L("Transcribing on this Mac")) {
            let captions = try await self.cove.transcribe(
                url: editor.project.edit.source, modelID: self.speechModel, language: self.speechLanguage
            ) {
                [weak self] progress in Task { @MainActor in self?.fraction = progress }
            }
            try Task.checkCancellation()
            var project = editor.project
            project.semantic = nil
            project.edit.captions = captions
            project.edit.style.showCaptions = true
            editor.project = project
        }
    }

    func cutSpeech(_ editor: Editor) {
        editor.pause()
        let snapshot = editor.project
        runJob(L("Editing speech with Cove")) {
            let proposal = try await self.cove.semanticEdit(
                edit: snapshot.speechForEditing, modelID: self.languageModel
            ) {
                [weak self] progress in Task { @MainActor in self?.fraction = progress }
            }
            try Task.checkCancellation()
            guard editor.project == snapshot else { return }
            try editor.project.apply(proposal)
            editor.seek(0)
        }
    }

    func writeNotes(_ editor: Editor) {
        editor.pause()
        runJob(L("Writing with Cove")) {
            let notes = try await self.cove.notes(edit: editor.edit, modelID: self.languageModel)
            try Task.checkCancellation()
            editor.project.notes = notes
        }
    }

    func export(_ editor: Editor, ext: String) {
        let edit = editor.edit
        let picker = NSSavePanel()
        picker.allowedContentTypes = [UTType(filenameExtension: ext) ?? .data]
        picker.nameFieldStringValue = edit.source.deletingPathExtension().lastPathComponent + " - Edited." + ext
        guard let window else { return }
        picker.beginSheetModal(for: window.attachedSheet ?? window) { [weak self] response in
            if response == .OK, let url = picker.url { self?.write(edit, ext: ext, to: url) }
        }
    }

    private func write(_ edit: Edit, ext: String, to url: URL) {
        let files = FileManager.default
        let source = edit.source.resolvingSymlinksInPath().standardizedFileURL
        let destination = url.resolvingSymlinksInPath().standardizedFileURL
        // Reject aliases and hard links too, including case variants on a case-insensitive volume.
        let originalID = try? source.resourceValues(forKeys: [.fileResourceIdentifierKey]).fileResourceIdentifier
        let destinationID = try? destination.resourceValues(forKeys: [.fileResourceIdentifierKey])
            .fileResourceIdentifier
        guard source != destination, originalID?.isEqual(destinationID) != true else {
            issue = L("Choose a different name to preserve the original movie.")
            return
        }
        panel = nil
        exported = nil
        runJob(localizedFormat("Exporting %@", ext.uppercased())) {
            let staging = url.deletingLastPathComponent().appendingPathComponent(
                ".screenly-\(UUID().uuidString).\(ext)")
            defer { try? FileManager.default.removeItem(at: staging) }
            if ext == "srt" {
                try edit.subtitles.write(to: staging, atomically: true, encoding: .utf8)
            } else {
                try await Renderer.export(edit, to: staging) { [weak self] progress in
                    Task { @MainActor in self?.fraction = progress }
                }
            }
            try Task.checkCancellation()
            if files.fileExists(atPath: url.path) {
                _ = try files.replaceItemAt(url, withItemAt: staging)
            } else {
                try files.moveItem(at: staging, to: url)
            }
            self.exported = url
        }
    }
}

func clockText(_ value: Double) -> String {
    let seconds = value.isFinite ? max(0, Int(value)) : 0
    let time = String(format: "%02d:%02d", seconds / 60 % 60, seconds % 60)
    return seconds < 3600 ? time : "\(seconds / 3600):" + time
}
