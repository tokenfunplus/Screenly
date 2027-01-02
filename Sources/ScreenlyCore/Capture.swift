import AVFoundation
import AppKit
import ScreenCaptureKit

public enum CaptureKind: String, CaseIterable, Sendable {
    case display, window, region
}

public struct CaptureSource: Identifiable, Hashable, Sendable {
    public let kind: CaptureKind
    public let name: String
    public let pixelSize: CGSize
    fileprivate let number: UInt32
    let process: pid_t?
    fileprivate let frame: CGRect
    fileprivate let region: CGRect?

    public var id: String {
        "\(kind.rawValue)-\(number)-\(process ?? 0)-\(region?.debugDescription ?? "")"
    }
}

enum CaptureGeometry {
    /// Keep even sides for H.264 and fit inside a UHD pixel budget on large displays.
    static func outputSize(points: CGSize, scale: CGFloat) -> CGSize {
        let factor = min(
            scale, 3840 / max(points.width, points.height),
            sqrt((3840 * 2160) / (points.width * points.height)))
        func even(_ value: CGFloat) -> CGFloat { max(2, floor(value * factor / 2) * 2) }
        return CGSize(width: even(points.width), height: even(points.height))
    }

    /// Window content may have been resized since recording started. Account for letterboxing.
    static func normalized(_ point: CGPoint, in frame: CGRect, output: CGSize) -> CGPoint? {
        guard frame.contains(point), frame.width > 0, frame.height > 0 else { return nil }
        let scale = min(output.width / frame.width, output.height / frame.height)
        return CGPoint(
            x: 0.5 + (point.x - frame.midX) * scale / output.width,
            y: 0.5 + (point.y - frame.midY) * scale / output.height)
    }
}

enum CaptureIssue: LocalizedError {
    case missing, microphone, camera, device, busy, idle, ended, timeout, occupied, permission

    var errorDescription: String? {
        switch self {
        case .missing: "The capture area changed or closed. Refresh the sources and select it again."
        case .microphone:
            "Allow Screenly in System Settings → Privacy & Security → Microphone, or turn the microphone off."
        case .camera: "Allow camera access in System Settings or turn Camera off."
        case .device: "The chosen camera or microphone is unavailable. Check the device and try again."
        case .busy: "Another recording is already in progress."
        case .idle: "There is no active recording."
        case .ended: "Screen sharing ended."
        case .timeout: "macOS did not confirm the recording in time. Check the source file before retrying."
        case .occupied: "The recording destination already exists. Choose a new file."
        case .permission:
            "Allow Screenly in System Settings → Privacy & Security → Screen & System Audio Recording, then reopen Screenly."
        }
    }
}

@MainActor
public final class ScreenRecorder {
    public var onInterruption: ((String) -> Void)?
    private var recording: CaptureSession?
    private var preparing = false
    private(set) var lastInteractions: [CursorInteraction] = []

    public init() {}

    private func content() async throws -> SCShareableContent {
        do {
            return try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        } catch let error as SCStreamError where error.code == .userDeclined {
            throw CaptureIssue.permission
        }
    }

    private func screen(_ number: UInt32) -> NSScreen? {
        NSScreen.screens.first {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == number
        }
    }

    // Shared with window-only integration checks. Never enumerate other apps to recapture our own window.
    func windowSource(_ window: SCWindow) -> CaptureSource? {
        guard window.windowLayer == 0, window.frame.width >= 64, window.frame.height >= 64,
            let app = window.owningApplication
        else { return nil }
        let title = window.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let name =
            title.isEmpty || title == app.applicationName
            ? app.applicationName : app.applicationName + " — " + title
        let scale = SCContentFilter(desktopIndependentWindow: window).pointPixelScale
        return CaptureSource(
            kind: .window, name: name,
            pixelSize: CaptureGeometry.outputSize(points: window.frame.size, scale: CGFloat(scale)),
            number: window.windowID, process: app.processID, frame: window.frame, region: nil)
    }

    public func sources() async throws -> [CaptureSource] {
        let available = try await content()
        let displays = available.displays.map { display in
            let name = screen(display.displayID)?.localizedName ?? localizedFormat("Display %u", display.displayID)
            let scale = SCContentFilter(display: display, excludingWindows: []).pointPixelScale
            return CaptureSource(
                kind: .display, name: name,
                pixelSize: CaptureGeometry.outputSize(points: display.frame.size, scale: CGFloat(scale)),
                number: display.displayID, process: nil, frame: display.frame, region: nil)
        }
        let windows: [CaptureSource] = available.windows.compactMap { window in
            guard window.owningApplication?.processID != getpid() else { return nil }
            return windowSource(window)
        }
        return displays.sorted { $0.number == CGMainDisplayID() && $1.number != CGMainDisplayID() }
            + windows.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    public func selectRegion(on source: CaptureSource) async throws -> CaptureSource {
        guard source.kind != .window, let screen = screen(source.number),
            screen.frame.size == source.frame.size
        else { throw CaptureIssue.missing }
        let selection = try await RegionPicker.choose(on: screen)
        let size = CaptureGeometry.outputSize(points: selection.size, scale: screen.backingScaleFactor)
        return CaptureSource(
            kind: .region, name: localizedFormat("Region on %@", screen.localizedName), pixelSize: size,
            number: source.number, process: nil, frame: source.frame, region: selection)
    }

    private func filter(for source: CaptureSource, cleanDesktop: Bool = false) async throws -> SCContentFilter {
        // Revalidate the selection after any countdown, device change or permission prompt.
        let available =
            try await source.process == getpid() && source.kind == .window
            ? SCShareableContent.currentProcess : content()
        if source.kind == .window {
            guard
                let window = available.windows.first(where: {
                    $0.windowID == source.number && $0.owningApplication?.processID == source.process
                })
            else { throw CaptureIssue.missing }
            return SCContentFilter(desktopIndependentWindow: window)
        }
        guard let display = available.displays.first(where: { $0.displayID == source.number }),
            display.frame == source.frame
        else { throw CaptureIssue.missing }
        if cleanDesktop {
            // Keep open Finder windows, excluding icon layers and the notification host only from
            // this stream. Never change system-wide Finder preferences or Focus settings.
            let hidden = available.applications.filter {
                $0.processID == getpid()
                    || ["com.apple.finder", "com.apple.notificationcenterui"].contains($0.bundleIdentifier.lowercased())
            }
            let finder = available.windows.filter {
                $0.owningApplication?.bundleIdentifier == "com.apple.finder" && $0.windowLayer == 0
            }
            return SCContentFilter(display: display, excludingApplications: hidden, exceptingWindows: finder)
        }
        let ownApps = available.applications.filter { $0.processID == getpid() }
        if !ownApps.isEmpty {
            return SCContentFilter(display: display, excludingApplications: ownApps, exceptingWindows: [])
        }
        let ownWindows = available.windows.filter { $0.owningApplication?.processID == getpid() }
        return SCContentFilter(display: display, excludingWindows: ownWindows)
    }

    /// A single reduced still, requested only after choosing a capture target.
    public func preview(of source: CaptureSource, cleanDesktop: Bool = false) async throws -> CGImage {
        let filter = try await filter(for: source, cleanDesktop: cleanDesktop)
        return try await previewFrame(source, filter: filter)
    }

    /// Reuse the approved filter while the recorder is visible. No audio stream is opened.
    public func previewLoop(of source: CaptureSource, cleanDesktop: Bool, display: (CGImage) -> Void) async throws {
        let filter = try await filter(for: source, cleanDesktop: cleanDesktop)
        while !Task.isCancelled, recording == nil, !preparing {
            let frame = try await previewFrame(source, filter: filter)
            try Task.checkCancellation()
            display(frame)
            try await Task.sleep(for: .milliseconds(520))
        }
    }

    private func previewFrame(_ source: CaptureSource, filter: SCContentFilter) async throws -> CGImage {
        try Task.checkCancellation()
        let config = SCStreamConfiguration()
        let ratio = min(1, 1200 / max(source.pixelSize.width, source.pixelSize.height))
        config.width = max(2, Int(source.pixelSize.width * ratio))
        config.height = max(2, Int(source.pixelSize.height * ratio))
        config.showsCursor = false
        config.ignoreShadowsSingleWindow = true
        config.scalesToFit = true
        config.preservesAspectRatio = true
        if let region = source.region { config.sourceRect = region }
        return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
    }

    public func start(
        source: CaptureSource, microphone: Bool, systemAudio: Bool,
        pointerEffects: Bool, to url: URL, options: RecordingOptions = RecordingOptions()
    ) async throws {
        guard !preparing, recording == nil else { throw CaptureIssue.busy }
        guard !FileManager.default.fileExists(atPath: url.path) else { throw CaptureIssue.occupied }
        preparing = true
        defer { preparing = false }
        if microphone {
            guard await AVCaptureDevice.requestAccess(for: .audio) else { throw CaptureIssue.microphone }
        }
        let filter = try await filter(for: source, cleanDesktop: options.cleanDesktop)
        try Task.checkCancellation()
        let config = SCStreamConfiguration()
        let size = options.resolution.size(for: source.pixelSize)
        config.width = Int(size.width)
        config.height = Int(size.height)
        config.minimumFrameInterval = CMTime(value: 1, timescale: options.fps == 60 ? 60 : 30)
        config.queueDepth = 4
        config.streamName = "Screenly"
        config.showsCursor = !(pointerEffects && options.independentCursor)
        config.ignoreShadowsSingleWindow = true
        config.scalesToFit = true
        config.preservesAspectRatio = true
        config.captureMicrophone = microphone
        if microphone { config.microphoneCaptureDeviceID = options.microphoneID }
        config.capturesAudio = systemAudio
        config.excludesCurrentProcessAudio = true
        if let region = source.region { config.sourceRect = region }

        let session = CaptureSession()
        try await session.start(
            source: source, filter: filter, config: config, url: url, pointerEffects: pointerEffects)
        if let error = session.interrupted {
            _ = try? await session.stop()
            throw error
        }
        recording = session
        session.onInterruption = { [weak self] reason in self?.onInterruption?(reason) }
    }

    var startTime: Double? { recording?.started }
    var interruption: Error? { recording?.interrupted }

    /// Call this after a manual stop or an interruption. Publish the file only after this returns.
    public func stop() async throws -> (clicks: [PointerSample], motion: [PointerSample]) {
        guard let recording, !recording.stopping else { throw CaptureIssue.idle }
        defer { self.recording = nil }
        let clicks = try await recording.stop()
        lastInteractions = recording.interactions
        return (clicks, recording.motion)
    }
}

/// One delegate per recording keeps delayed callbacks from affecting a later capture.
@MainActor
final class CaptureSession: NSObject, SCStreamDelegate, SCRecordingOutputDelegate {
    private var stream: SCStream?
    private var output: SCRecordingOutput?
    private var monitor: Any?
    private var clicks: [PointerSample] = []
    private(set) var motion: [PointerSample] = []
    private var lastSample = -1.0
    private(set) var interactions: [CursorInteraction] = []
    private(set) var started: TimeInterval?
    private(set) var interrupted: Error?
    private var streamEnded = false
    private var singleWindow = false
    private var finished: Result<Void, Error>?
    private var waiting: CheckedContinuation<Void, Never>?
    private var timeout: Task<Void, Never>?
    private(set) var stopping = false
    var onInterruption: ((String) -> Void)?

    func start(
        source: CaptureSource, filter: SCContentFilter, config: SCStreamConfiguration,
        url: URL, pointerEffects: Bool
    ) async throws {
        let stream = SCStream(filter: filter, configuration: config, delegate: self)
        let file = SCRecordingOutputConfiguration()
        file.outputURL = url
        file.outputFileType = .mp4
        file.videoCodecType = .h264
        let output = SCRecordingOutput(configuration: file, delegate: self)
        try stream.addRecordingOutput(output)
        self.stream = stream
        self.output = output
        singleWindow = source.kind == .window
        do {
            try await stream.startCapture()
            if started == nil, interrupted == nil { await waitForOutput() }
            try Task.checkCancellation()
            if let interrupted { throw interrupted }
            guard let started else { throw CaptureIssue.timeout }
            guard pointerEffects else { return }
            let events: NSEvent.EventTypeMask = [
                .leftMouseDown, .rightMouseDown, .mouseMoved,
                .leftMouseDragged, .rightMouseDragged, .scrollWheel,
            ]
            if !config.showsCursor {
                let location = NSEvent.mouseLocation
                let point = CGPoint(x: location.x, y: CGDisplayBounds(CGMainDisplayID()).height - location.y)
                if let xy = source.position(of: point) { motion.append(.init(time: 0, x: xy.x, y: xy.y)) }
            }
            monitor = NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] event in
                guard let self, !self.stopping, event.timestamp >= started else { return }
                let click = event.type == .leftMouseDown || event.type == .rightMouseDown
                let time = event.timestamp - started
                guard click || time - self.lastSample >= 1.0 / 30 else { return }
                self.lastSample = time
                guard let point = event.cgEvent?.location, let xy = source.position(of: point) else {
                    // Mark an exit without retaining coordinates outside the selected area.
                    if let last = self.motion.last, last.x >= 0 {
                        self.motion.append(.init(time: time, x: -1, y: -1))
                    }
                    return
                }
                let drag = event.type == .leftMouseDragged || event.type == .rightMouseDragged
                if drag || event.type == .scrollWheel {
                    let kind: CursorInteraction.Kind = drag ? .drag : .scroll
                    if self.interactions.last?.kind != kind || time - (self.interactions.last?.time ?? -1) >= 0.22 {
                        self.interactions.append(.init(time: time, kind: kind, x: xy.x, y: xy.y))
                    }
                }
                let sample = PointerSample(time: time, x: xy.x, y: xy.y)
                if click { self.clicks.append(sample) }
                self.motion.append(sample)
            }
        } catch {
            stopping = true
            if !streamEnded { try? await stream.stopCapture() }
            self.stream = nil
            self.output = nil
            throw error
        }
    }

    func stop() async throws -> [PointerSample] {
        guard !stopping else { throw CaptureIssue.idle }
        stopping = true
        defer {
            stream = nil
            output = nil
        }
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        // stopCapture initiates finalization. Only the recording delegate can confirm the file.
        if !streamEnded {
            do { try await stream?.stopCapture() } catch { interrupted = interrupted ?? error }
        }
        if finished == nil { await waitForOutput() }
        guard let finished else { throw interrupted ?? CaptureIssue.timeout }
        try finished.get()
        return clicks
    }

    private func waitForOutput() async {
        await withCheckedContinuation { continuation in
            waiting = continuation
            timeout = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(15)) } catch { return }
                self?.resume()
            }
        }
    }

    private func resume() {
        timeout?.cancel()
        timeout = nil
        waiting?.resume()
        waiting = nil
    }

    func interrupt(_ error: Error) {
        guard !stopping, interrupted == nil else { return }
        interrupted = error
        resume()
        onInterruption?(error.localizedDescription)
    }

    func complete(_ result: Result<Void, Error>) {
        guard finished == nil else { return }
        finished = result
        resume()
        switch result {
        case .failure(let error): interrupt(error)
        case .success: interrupt(CaptureIssue.ended)
        }
    }

    nonisolated func recordingOutputDidStartRecording(_ recordingOutput: SCRecordingOutput) {
        let duration = recordingOutput.recordedDuration.seconds
        let epoch = ProcessInfo.processInfo.systemUptime - (duration.isFinite ? max(0, duration) : 0)
        Task { @MainActor in
            guard !stopping else { return }
            started = epoch
            resume()
        }
    }

    nonisolated func recordingOutputDidFinishRecording(_ recordingOutput: SCRecordingOutput) {
        Task { @MainActor in complete(.success(())) }
    }

    nonisolated func recordingOutput(_ recordingOutput: SCRecordingOutput, didFailWithError error: Error) {
        Task { @MainActor in complete(.failure(error)) }
    }

    nonisolated func stream(_ stream: SCStream, didStopWithError error: Error) {
        Task { @MainActor in
            streamEnded = true
            interrupt(error)
        }
    }

    @available(macOS 15.2, *)
    nonisolated func streamDidBecomeInactive(_ stream: SCStream) {
        Task { @MainActor in
            if singleWindow { interrupt(CaptureIssue.ended) }
        }
    }
}

extension CaptureSource {
    @MainActor func position(of point: CGPoint) -> CGPoint? {
        var bounds = frame
        if let region {
            bounds = region.offsetBy(dx: frame.minX, dy: frame.minY)
        } else if kind == .window {
            // Only record clicks that land on the chosen window, following moves and resizes.
            let screenPoint = CGPoint(x: point.x, y: CGDisplayBounds(CGMainDisplayID()).height - point.y)
            guard NSWindow.windowNumber(at: screenPoint, belowWindowWithWindowNumber: 0) == Int(number),
                let windows = CGWindowListCopyWindowInfo(.optionIncludingWindow, number) as? [[String: Any]],
                let info = windows.first?[kCGWindowBounds as String] as? NSDictionary,
                let current = CGRect(dictionaryRepresentation: info)
            else { return nil }
            bounds = current
        }
        return CaptureGeometry.normalized(point, in: bounds, output: pixelSize)
    }
}

extension CaptureSource {
    /// Only attribute keyboard shortcuts and focus changes to a foreground window within
    /// the chosen source. An app may have unrelated windows on another display.
    @MainActor func foregroundPosition(pid: pid_t) -> CGPoint? {
        guard pid != getpid(), process == nil || process == pid,
            let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]],
            let visible = list.first(where: {
                $0[kCGWindowOwnerPID as String] as? pid_t == pid && $0[kCGWindowLayer as String] as? Int == 0
            }), let bounds = visible[kCGWindowBounds as String] as? NSDictionary,
            let window = CGRect(dictionaryRepresentation: bounds)
        else { return nil }
        if kind == .window {
            guard visible[kCGWindowNumber as String] as? UInt32 == number else { return nil }
            return CGPoint(x: 0.5, y: 0.5)
        }
        let target = region?.offsetBy(dx: frame.minX, dy: frame.minY) ?? frame
        let area = window.intersection(target)
        guard !area.isNull, !area.isEmpty else { return nil }
        return position(of: CGPoint(x: area.midX, y: area.midY))
    }

    /// Convert a ScreenCaptureKit frame from top-left global coordinates to AppKit coordinates.
    @MainActor public var annotationBounds: CGRect? {
        var bounds = frame
        if let region {
            bounds = region.offsetBy(dx: frame.minX, dy: frame.minY)
        } else if kind == .window {
            guard let windows = CGWindowListCopyWindowInfo(.optionIncludingWindow, number) as? [[String: Any]],
                let info = windows.first?[kCGWindowBounds as String] as? NSDictionary,
                let current = CGRect(dictionaryRepresentation: info)
            else { return nil }
            bounds = current
        }
        return CGRect(
            x: bounds.minX, y: CGDisplayBounds(CGMainDisplayID()).height - bounds.maxY,
            width: bounds.width, height: bounds.height)
    }
}
