import AVFoundation
import AppKit
import ScreenlyCore
import SwiftUI
import UniformTypeIdentifiers

enum Panel: String, Identifiable {
    case source, cove, export, guideExport, commands, languages, quality, queue, automation
    var id: String { rawValue }
}

enum Phase { case idle, preparing, recording, pausing, paused, stopping }

@MainActor
final class Studio: NSObject, ObservableObject {
    let recordingHUD = RecordingHUD()
    @Published var pendingClip: ClipRecordingRequest?
    @Published var libraryOpen = true
    @Published var backgroundJob: UUID?
    @Published var backgroundProgress = 0.0
    @Published var backgroundETA: Double?
    @Published var deliveryFailure: String?
    var restoringQueue = false
    var queueWorker: Task<Void, Never>?
    let recorder = ScreenRecorder()
    let cove = CoveSession()
    weak var window: NSWindow?
    @Published var editor: Editor?
    @Published var tutorial: TutorialMode = .video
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
    @Published var recording: RecordingSequence?
    @Published var captureOptions = RecordingOptions()
    @Published var countdown = true
    @Published var countdownLeft = 0
    @Published var globalKeys = UserDefaults.standard.bool(forKey: "globalRecordingKeys")
    @Published var recordingKeys = RecordingAction.allCases.map(\.defaultLetter)
    private lazy var shortcuts = RecordingShortcuts(studio: self)
    private let annotation = RecordingAnnotation()
    private var transition: Task<Void, Never>?
    private var statusItem: NSStatusItem?
    private var timer: Timer?

    var running: Bool { operation != nil }
    var canNavigate: Bool { phase == .idle && !running && panel == nil }

    override init() {
        super.init()
        restoreQueue()
        if let keys = UserDefaults.standard.stringArray(forKey: "recordingKeys"),
            keys.count == recordingKeys.count,
            keys.allSatisfy({ key in RecordingAction.letters.contains { $0.0 == key } })
        {
            recordingKeys = keys
        }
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
        if sheet == .export && tutorial == .choice { return }
        panel = sheet == .export && tutorial.usesGuide ? .guideExport : sheet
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

    func library() {
        guard canNavigate else { return }
        home()
        libraryOpen = true
    }

    func home() {
        guard canNavigate else { return }
        editor?.close()
        editor = nil
        libraryOpen = false
        pendingClip = nil
        tutorial = .video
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

    var recordingActive: Bool { phase == .recording || phase == .paused }

    func updateRecordingShortcuts() {
        shortcuts.uninstall()
        UserDefaults.standard.set(recordingKeys, forKey: "recordingKeys")
        if globalKeys, !shortcuts.install(keys: recordingKeys) {
            globalKeys = false
            issue = L("A shortcut is already in use. Choose four available keys.")
        }
        UserDefaults.standard.set(globalKeys, forKey: "globalRecordingKeys")
    }

    func performRecordingAction(_ action: RecordingAction) {
        switch action {
        case .record:
            if recordingActive {
                stopRecording()
            } else if countdownLeft > 0 {
                cancelCountIn()
            } else if canNavigate, editor == nil, window?.attachedSheet == nil {
                libraryOpen = false
                if selection == nil {
                    reveal()
                    chooseSource()
                } else {
                    record()
                }
            } else {
                reveal()
            }
        case .pause: togglePause()
        case .mark: addMarker()
        case .draw: annotate(.pen)
        }
    }

    func record() {
        guard canNavigate, editor == nil, let selection else { return }
        do {
            let date = DateFormatter()
            date.locale = Locale(identifier: "en_US_POSIX")
            date.dateFormat = "yyyy-MM-dd HH.mm.ss.SSS"
            let name = "Screenly \(date.string(from: Date()))"
            let url = try Self.recordings().appendingPathComponent(name).appendingPathExtension("mp4")
            let sequence = RecordingSequence(
                recorder: recorder, source: selection, microphone: microphone, systemAudio: systemAudio,
                pointerEffects: pointerEffects, options: captureOptions, to: url)
            sequence.onInterruption = { [weak self] reason in self?.stopRecording(reason: reason) }
            recording = sequence
            resumeTake(first: true)
        } catch { issue = error.localizedDescription }
    }

    private func resumeTake(first: Bool = false, retake: Bool = false) {
        guard let recording, first || phase == .paused else { return }
        phase = .preparing
        transition = Task {
            defer { transition = nil }
            do {
                try await recording.authorize()
                if countdown && (first || retake) {
                    reveal()
                    for second in (1...3).reversed() {
                        countdownLeft = second
                        try await Task.sleep(for: .seconds(1))
                    }
                    countdownLeft = 0
                }
                try await recording.resume(retake: retake)
                started = Date().addingTimeInterval(-recording.time)
                phase = .recording
                showTimer()
                recordingHUD.present(studio: self)
                if statusItem?.isVisible == true { window?.orderOut(nil) }
            } catch {
                countdownLeft = 0
                if recording.hasTakes {
                    phase = .paused
                    updateClock()
                } else {
                    clearRecording()
                }
                reveal()
                if !(error is CancellationError) { issue = error.localizedDescription }
            }
        }
    }

    func cancelCountIn() {
        if countdownLeft > 0 { transition?.cancel() }
    }

    func togglePause(retake: Bool = false) {
        if phase == .paused {
            resumeTake(retake: retake)
            return
        }
        guard phase == .recording, let recording else { return }
        annotation.close()
        phase = .pausing
        updateClock()
        Task {
            do {
                try await recording.pause()
                phase = .paused
                updateClock()
                if retake { resumeTake(retake: true) }
            } catch {
                let saved = recording.hasTakes
                if saved {
                    phase = .paused
                    updateClock()
                } else {
                    clearRecording()
                }
                reveal()
                issue = L(error.localizedDescription) + "\n" + L("Look for recoverable takes in Movies / Screenly.")
            }
        }
    }

    func addMarker() {
        guard phase == .recording else { return }
        recording?.mark()
        updateClock()
    }

    func annotate(_ tool: CaptureDrawing.Kind) {
        guard phase == .recording, let recording else { return }
        if annotation.isActive {
            annotation.close()
            return
        }
        if statusItem?.isVisible == true { window?.orderOut(nil) }
        annotation.show(tool, sequence: recording)
    }

    private func showTimer() {
        if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            let button = item.button
            button?.imagePosition = .imageLeading
            button?.target = self
            button?.action = #selector(timerAction)
            button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button?.toolTip = L("Menu bar timer · Click to stop, right-click for controls.")
            button?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
            statusItem = item
        }
        timer?.invalidate()
        updateClock()
        let ticker = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateClock() }
        }
        RunLoop.main.add(ticker, forMode: .common)
        timer = ticker
    }

    private func updateClock() {
        guard let recording else { return }
        let paused = phase != .recording
        let meter = paused ? 0 : recording.meter
        let title = paused ? "pause.circle.fill" : "stop.circle.fill"
        let button = statusItem?.button
        if button?.image == nil || button?.contentTintColor != (paused ? NSColor.systemOrange : NSColor.systemRed) {
            button?.image = NSImage(systemSymbolName: title, accessibilityDescription: L("Stop recording"))
            button?.contentTintColor = paused ? .systemOrange : .systemRed
        }
        let levels = ["▁", "▂", "▃", "▄", "▅", "▆", "▇", "█"]
        let level = recording.microphone && !paused ? " " + levels[Int(meter * 7)] : ""
        let markers = recording.markerCount > 0 ? " ⚑\(recording.markerCount)" : ""
        button?.title = " " + clockText(recording.time) + level + markers
    }

    @objc private func timerAction() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            guard let button = statusItem?.button else { return }
            let menu = NSMenu()
            menu.autoenablesItems = false
            func item(_ label: String, action: Selector, enabled: Bool, tag: Int = 0) {
                let entry = menu.addItem(withTitle: label, action: action, keyEquivalent: "")
                entry.target = self
                entry.isEnabled = enabled
                entry.tag = tag
            }
            item(L("Show controls"), action: #selector(showControls), enabled: true)
            item(
                phase == .paused ? L("Resume") : L("Pause"), action: #selector(pauseFromMenu), enabled: recordingActive)
            item(L("Add marker"), action: #selector(markFromMenu), enabled: phase == .recording)
            item(L("Retake segment"), action: #selector(retakeFromMenu), enabled: recordingActive)
            menu.addItem(.separator())
            for (index, tool) in CaptureDrawing.Kind.allCases.enumerated() {
                item(tool.title, action: #selector(toolFromMenu(_:)), enabled: phase == .recording, tag: index)
            }
            menu.addItem(.separator())
            item(L("Stop recording"), action: #selector(stopFromMenu), enabled: recordingActive)
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: 0), in: button)
        } else {
            stopRecording()
        }
    }

    @objc private func showControls() { reveal() }
    @objc private func pauseFromMenu() { togglePause() }
    @objc private func markFromMenu() { addMarker() }
    @objc private func retakeFromMenu() { togglePause(retake: true) }
    @objc private func stopFromMenu() { stopRecording() }
    @objc private func toolFromMenu(_ item: NSMenuItem) { annotate(CaptureDrawing.Kind.allCases[item.tag]) }

    private func clearRecording() {
        recordingHUD.dismiss()
        annotation.close()
        timer?.invalidate()
        timer = nil
        if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
        statusItem = nil
        phase = .idle
        recording = nil
    }

    func stopRecording(reason: String? = nil) {
        guard recordingActive, let recording else { return }
        recordingHUD.dismiss()
        annotation.close()
        phase = .stopping
        updateClock()
        reveal()
        Task {
            do {
                let result = try await recording.finish()
                clearRecording()
                open(
                    result.movie, clicks: result.clicks, motion: result.motion, capture: result.metadata,
                    retakes: result.retakes, newRecording: true)
                if let reason { issue = L(reason) }
            } catch {
                clearRecording()
                issue = L(error.localizedDescription) + "\n" + L("Look for recoverable takes in Movies / Screenly.")
            }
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

    func open(
        _ url: URL, clicks: [PointerSample] = [], motion: [PointerSample] = [], capture: CaptureMetadata? = nil,
        retakes: [TimeSpan] = [], newRecording: Bool = false
    ) {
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
            var project: Project
            if FileManager.default.fileExists(atPath: file.path) {
                project = try Project.load(from: file, movie: url, duration: duration)
            } else {
                project = Project(edit: Edit(source: url, duration: duration, clicks: clicks, motion: motion))
                project.edit.capture = capture
                for span in retakes {
                    project.removeRange(TimeSpan(start: max(0, span.start), end: min(duration, span.end)))
                }
            }
            if newRecording, let request = self.pendingClip {
                try project.save(to: file)
                project = try await request.assemble(with: project, in: Self.recordings())
            }
            try self.installProject(project, newRecording: newRecording && self.pendingClip == nil)
        }
    }

    func installProject(_ project: Project, newRecording: Bool) throws {
        let url = project.edit.source
        let file = try Project.file(for: url)
        try project.save(to: file)
        pendingClip = nil
        libraryOpen = false
        self.editor?.close()
        let editor = Editor(project: project, file: file)
        editor.report = { [weak self] message in self?.issue = message }
        self.tutorial = newRecording ? .choice : .video
        self.editor = editor
        self.selection = nil
        self.sources = []
        self.exported = nil
        self.recent = url
        UserDefaults.standard.set(url, forKey: "recentMovie")
        editor.start()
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
            project.replaceCaptions(project.corrected(captions))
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

    @Published var deliveries: [RenderDelivery] = [] { didSet { saveQueue() } }

    func export(_ editor: Editor, ext: String, options: DeliveryOptions = .init(), queue: Bool = false) {
        let edit = editor.edit
        let picker = NSSavePanel()
        picker.allowedContentTypes = [UTType(filenameExtension: ext) ?? .data]
        picker.nameFieldStringValue = edit.source.deletingPathExtension().lastPathComponent + " - Edited." + ext
        guard let window else { return }
        picker.beginSheetModal(for: window.attachedSheet ?? window) { [weak self] response in
            guard let self, response == .OK, let url = picker.url else { return }
            let task = RenderDelivery(edit: edit, ext: ext, url: url, options: options)
            if !RenderDelivery.valid(self.deliveries + [task]) {
                self.issue = L("Choose a different name to preserve the original movie.")
                return
            }
            if queue {
                self.deliveries.append(task)
            } else {
                self.deliver([task], queued: false)
            }
        }
    }

    func deliver(_ requests: [RenderDelivery], queued: Bool = true) {
        guard !requests.isEmpty, !running else { return }
        if queued {
            startQueue()
            return
        }
        guard RenderDelivery.valid(deliveries + requests) else {
            issue = L("Choose a different name to preserve the original movie.")
            return
        }
        panel = nil
        exported = nil
        runJob(L("Export")) {
            for (index, task) in requests.enumerated() {
                try Task.checkCancellation()
                self.operation =
                    localizedFormat("Exporting %@", task.ext.uppercased()) + "  \(index+1)/\(requests.count)"
                self.fraction = 0
                try await task.write { [weak self] value in
                    Task { @MainActor in self?.fraction = value }
                }

                self.exported = task.url
            }
        }
    }
}

func clockText(_ value: Double) -> String {
    let seconds = value.isFinite ? max(0, Int(value)) : 0
    let time = String(format: "%02d:%02d", seconds / 60 % 60, seconds % 60)
    return seconds < 3600 ? time : "\(seconds / 3600):" + time
}
