import AVFoundation
import AppKit

public struct CaptureResult {
    public let movie: URL
    public let clicks: [PointerSample]
    public let motion: [PointerSample]
    public let metadata: CaptureMetadata
    /// Earlier takes remain in the original file. Hide them with reversible project cuts.
    public let retakes: [TimeSpan]
}

/// Owns one logical recording, potentially made of several finalized takes.
@MainActor
public final class RecordingSequence {
    public let source: CaptureSource
    public let microphone: Bool
    public let options: RecordingOptions
    public var onInterruption: ((String) -> Void)?
    private let recorder: ScreenRecorder
    private let systemAudio: Bool
    private let pointerEffects: Bool
    private let destination: URL
    private let folder: URL
    private var clips: [CaptureSegment] = []
    private var retakes: [TimeSpan] = []
    private var pendingRetake: TimeSpan?
    private var devices: CaptureDevices?
    private var offset = 0.0
    private var metadata: CaptureMetadata
    private var checkpoint: CaptureMetadata?
    private var listeners: CaptureListeners?
    private var activeMovie: URL?
    private var activeDevices: URL?
    private var elapsed = 0.0

    public init(
        recorder: ScreenRecorder, source: CaptureSource, microphone: Bool, systemAudio: Bool,
        pointerEffects: Bool, options: RecordingOptions, to destination: URL
    ) {
        self.recorder = recorder
        self.source = source
        self.microphone = microphone
        self.systemAudio = systemAudio
        self.pointerEffects = pointerEffects
        self.options = options
        self.destination = destination
        self.metadata = CaptureMetadata(fps: options.fps)
        if pointerEffects && options.independentCursor { self.metadata.independentCursor = true }
        self.folder = destination.deletingLastPathComponent().appendingPathComponent(
            destination.deletingPathExtension().lastPathComponent + " - " + UUID().uuidString + ".takes",
            isDirectory: true)
    }

    public var meter: Double { devices?.volume ?? 0 }
    public var markerCount: Int { metadata.markers.count }
    public var hasTakes: Bool { !clips.isEmpty }
    public var time: Double {
        guard activeMovie != nil, let epoch = recorder.startTime else { return elapsed }
        return elapsed + max(0, ProcessInfo.processInfo.systemUptime - epoch)
    }

    public func authorize() async throws {
        try await CaptureDevices.authorize(camera: options.camera, microphone: microphone)
        if options.showShortcuts || options.inputFocus, !AXIsProcessTrusted() {
            throw CapturePermission.shortcuts
        }
    }

    public func resume(retake: Bool = false) async throws {
        guard activeMovie == nil else { throw CaptureIssue.busy }
        guard !FileManager.default.fileExists(atPath: destination.path) else { throw CaptureIssue.occupied }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let id = UUID().uuidString
        let video = folder.appendingPathComponent(id + ".mp4")
        let side = folder.appendingPathComponent(id + ".mov")
        let input: CaptureDevices? = microphone || options.camera ? CaptureDevices() : nil
        input?.onEnd = { [weak self] reason in self?.onInterruption?(reason) }
        recorder.onInterruption = { [weak self] reason in self?.onInterruption?(reason) }
        var startedScreen = false
        do {
            try await input?.prepare(
                camera: options.camera, microphone: microphone, cameraID: options.cameraID,
                microphoneID: options.microphoneID)
            try Task.checkCancellation()
            // ScreenCaptureKit handles system audio. Narration stays on a distinct AAC track.
            try await recorder.start(
                source: source, microphone: false, systemAudio: systemAudio,
                pointerEffects: pointerEffects, to: video, options: options)
            startedScreen = true
            guard let start = recorder.startTime else { throw CaptureIssue.timeout }
            if let input { offset = try await input.start(to: side) - start }
            if let error = recorder.interruption { throw error }
            try Task.checkCancellation()
            devices = input
            activeMovie = video
            activeDevices = input == nil ? nil : side
            if retake, let last = clips.last {
                pendingRetake = TimeSpan(start: max(0, elapsed - last.duration), end: elapsed)
            }
            checkpoint = metadata
            listeners = CaptureListeners(
                source: source, shortcuts: options.showShortcuts, focus: pointerEffects, input: options.inputFocus,
                shortcut: { [weak self] label in
                    guard let self else { return }
                    let start = self.time
                    if let previous = self.metadata.shortcuts.indices.last {
                        self.metadata.shortcuts[previous].end = min(start, self.metadata.shortcuts[previous].end)
                    }
                    self.metadata.shortcuts.append(Caption(start: start, end: start + 1.4, text: label))
                },
                activation: { [weak self] point, isTextField in
                    guard let self else { return }
                    if self.metadata.focus == nil { self.metadata.focus = [] }
                    let time = self.time
                    self.metadata.focus?.append(PointerSample(time: time, x: point.x, y: point.y))
                    if isTextField {
                        if self.metadata.interactions == nil { self.metadata.interactions = [] }
                        self.metadata.interactions?.append(
                            .init(time: time, kind: .typingFocus, x: point.x, y: point.y))
                    }
                })
        } catch {
            if startedScreen { _ = try? await recorder.stop() }
            try? await input?.stop()
            // Remove only an empty staging directory. Leave recoverable partial takes intact.
            removeEmptyStagingFolder()
            throw error
        }
    }

    public func mark() {
        guard activeMovie != nil, time - (metadata.markers.last ?? -1) > 0.1 else { return }
        metadata.markers.append(time)
    }

    public func add(_ drawing: CaptureDrawing) {
        guard activeMovie != nil, drawing.start >= elapsed, drawing.end > drawing.start else { return }
        metadata.drawings.append(drawing)
    }

    public func pause() async throws {
        guard let movie = activeMovie else { throw CaptureIssue.idle }
        listeners?.stop()
        listeners = nil
        let sidecar = activeDevices
        let inputs = devices
        activeMovie = nil
        activeDevices = nil
        devices = nil
        recorder.onInterruption = nil
        inputs?.onEnd = nil
        var accepted = false
        defer {
            if !accepted, let checkpoint { metadata = checkpoint }
            checkpoint = nil
            pendingRetake = nil
        }
        // Stop both inputs before waiting for either encoder to flush to disk.
        async let inputEnd: Void? = inputs?.stop()
        let track = try await recorder.stop()
        try await inputEnd
        let duration = try await CaptureSegments.duration(of: movie)
        if !recorder.lastInteractions.isEmpty {
            if metadata.interactions == nil { metadata.interactions = [] }
            for var interaction in recorder.lastInteractions where interaction.time < duration {
                interaction.time += elapsed
                metadata.interactions?.append(interaction)
            }
        }
        clips.append(
            CaptureSegment(
                movie: movie, devices: sidecar, offset: offset, duration: duration,
                clicks: track.clicks, motion: track.motion))
        if let pendingRetake { retakes.append(pendingRetake) }
        accepted = true
        elapsed += duration
        metadata.markers = metadata.markers.filter { $0 <= elapsed }
        metadata.focus?.removeAll { $0.time > elapsed }
        metadata.interactions?.removeAll { $0.time > elapsed }
        metadata.shortcuts.removeAll { $0.start >= elapsed || $0.end <= $0.start }
        if let last = metadata.shortcuts.indices.last {
            metadata.shortcuts[last].end = min(elapsed, metadata.shortcuts[last].end)
        }
        metadata.drawings.removeAll { $0.start >= elapsed }
        for index in metadata.drawings.indices where metadata.drawings[index].end > elapsed {
            metadata.drawings[index].end = elapsed
        }
        try? TakeJournal.write(clips, metadata: metadata, retakes: retakes, in: folder)
    }

    private func removeEmptyStagingFolder() {
        // rmdir refuses to remove a directory containing any files.
        _ = folder.withUnsafeFileSystemRepresentation { path in
            guard let path else { return Int32(-1) }
            return rmdir(path)
        }
    }

    public func finish() async throws -> CaptureResult {
        if activeMovie != nil { try await pause() }
        metadata.camera = try await CaptureSegments.join(
            clips, microphone: microphone, camera: options.camera, to: destination)
        var clicks: [PointerSample] = []
        var motion: [PointerSample] = []
        var cursor = 0.0
        for clip in clips {
            func shifted(_ sample: PointerSample) -> PointerSample {
                PointerSample(time: cursor + min(clip.duration, sample.time), x: sample.x, y: sample.y)
            }
            clicks += clip.clicks.map(shifted)
            if metadata.independentCursor == true && cursor > 0 {
                motion.append(.init(time: cursor, x: -1, y: -1))
            }
            motion += clip.motion.map(shifted)
            cursor += clip.duration
        }
        // A failed retry can leave an unassembled partial recording. Remove only joined takes.
        for clip in clips {
            try? FileManager.default.removeItem(at: clip.movie)
            if let devices = clip.devices { try? FileManager.default.removeItem(at: devices) }
        }
        TakeJournal.clear(in: folder)
        removeEmptyStagingFolder()
        return CaptureResult(movie: destination, clicks: clicks, motion: motion, metadata: metadata, retakes: retakes)
    }
}

private enum CapturePermission: LocalizedError {
    case shortcuts
    var errorDescription: String? {
        "Allow Screenly in System Settings → Privacy & Security → Accessibility, or turn off shortcut highlights and typing focus."
    }
}

@MainActor
private final class CaptureListeners {
    private var keys: Any?
    private var windows: NSObjectProtocol?
    private var focusTask: Task<Void, Never>?

    init(
        source: CaptureSource, shortcuts: Bool, focus: Bool, input: Bool,
        shortcut: @escaping (String) -> Void, activation: @escaping (CGPoint, Bool) -> Void
    ) {
        if shortcuts {
            // The monitor never reads text, clipboard data, or individual unmodified keys.
            keys = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { event in
                guard event.modifierFlags.contains(.command), !event.isARepeat,
                    let app = NSWorkspace.shared.frontmostApplication,
                    let label = ShortcutLabel.display(code: event.keyCode, flags: event.modifierFlags),
                    source.foregroundPosition(pid: app.processIdentifier) != nil
                else { return }
                shortcut(label)
            }
        }
        if input {
            focusTask = Task {
                var previous: CGPoint?
                var last = 0.0
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .milliseconds(660)) } catch { break }
                    guard let app = NSWorkspace.shared.frontmostApplication else { continue }
                    let pid = app.processIdentifier
                    guard pid != getpid(), source.process == nil || pid == source.process else { continue }
                    let point = await Task.detached(priority: .utility) { InputPosition.point(in: pid) }.value
                    guard !Task.isCancelled, NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
                        let point, let focus = source.position(of: point)
                    else {
                        previous = nil
                        continue
                    }
                    let now = ProcessInfo.processInfo.systemUptime
                    if let previous, hypot(previous.x - focus.x, previous.y - focus.y) < 0.06,
                        now - last < 2.5
                    {
                        continue
                    }
                    activation(focus, true)
                    previous = focus
                    last = now
                }
            }
        }
        if focus && source.kind != .window {
            windows = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
            ) { notification in
                MainActor.assumeIsolated {
                    guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                        let position = source.foregroundPosition(pid: app.processIdentifier)
                    else { return }
                    activation(position, false)
                }
            }
        }
    }

    func stop() {
        focusTask?.cancel()
        focusTask = nil
        if let keys { NSEvent.removeMonitor(keys) }
        if let windows { NSWorkspace.shared.notificationCenter.removeObserver(windows) }
        keys = nil
        windows = nil
    }
}

enum ShortcutLabel {
    // Only render a fixed set of common Command shortcuts, using physical ANSI key positions.
    static func display(code: UInt16, flags: NSEvent.ModifierFlags) -> String? {
        let keys: [UInt16: String] = [
            0: "A", 1: "S", 2: "D", 3: "F", 6: "Z", 7: "X", 8: "C", 9: "V",
            13: "W", 15: "R", 17: "T", 31: "O", 32: "U", 35: "P", 37: "L", 40: "K", 45: "N", 36: "↩",
        ]
        guard flags.contains(.command), let key = keys[code] else { return nil }
        return (flags.contains(.control) ? "⌃" : "") + (flags.contains(.option) ? "⌥" : "")
            + (flags.contains(.shift) ? "⇧" : "") + "⌘" + key
    }
}
