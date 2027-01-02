import AVFoundation
import AppKit
import Combine
import ScreenlyCore
import SwiftUI

@MainActor
final class Editor: ObservableObject {
    let player = AVPlayer()
    let file: URL
    var report: (String) -> Void = { _ in }
    @Published var project: Project {
        didSet {
            guard project != oldValue else { return }
            updateHistory(previous: oldValue)
            scheduleSave()
            if oldValue.edit != project.edit || oldValue.start != project.start || oldValue.end != project.end
                || oldValue.removePauses != project.removePauses || oldValue.semantic != project.semantic
                || oldValue.manualCuts != project.manualCuts
            {
                rebuild()
            }
        }
    }
    @Published private(set) var edit: Edit
    @Published private(set) var analysis: AudioAnalysis?
    @Published private(set) var loadingAudio = true
    @Published private(set) var preparing = true
    @Published private(set) var time = 0.0
    @Published private(set) var playing = false
    @Published var tab = 0
    @Published var clipDraft: ClipDraft?
    @Published var selectedStepID: UUID?
    @Published var showSteps = true
    @Published var showInspector = true
    @Published var privacyTerms = ""
    @Published var selection: TimeSpan?
    @Published private(set) var versions = [ProjectVersion]()
    @Published private(set) var copying = false
    @Published var copied = false
    private var undoStack = [Project]()
    private var redoStack = [Project]()
    private var restoring = false
    private var mergeGroup: String?
    private var lastChange = Date.distantPast
    private var lastCheckpoint = Date.distantPast
    private var checkpointCandidate: Project?
    private var loaded: Edit?
    private var saveTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?
    private var audioTask: Task<Void, Never>?
    private var copyTask: Task<Void, Never>?
    private var ticker: Any?
    private var playerStatus: NSKeyValueObservation?
    private var playback: NSKeyValueObservation?
    private var closed = false
    private var scrubbing = false
    private var previewWindow: PreviewFullscreen?

    init(project: Project, file: URL) {
        self.project = project
        self.file = file
        self.edit = project.timeline(pauses: [])
    }

    var duration: Double { edit.outputDuration }
    var sourceTime: Double { edit.sourceTime(at: time) }
    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    func start() {
        save()
        versions = (try? ProjectStore.versions(for: file)) ?? []
        ticker = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 24), queue: .main) {
            [weak self] stamp in
            MainActor.assumeIsolated {
                guard let self, !self.preparing, !self.scrubbing, stamp.seconds.isFinite else { return }
                self.time = min(self.duration, max(0, stamp.seconds))
            }
        }
        playback = player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            Task { @MainActor in self?.playing = player.timeControlStatus != .paused }
        }
        rebuild(immediate: true)
        audioTask = Task {
            defer { loadingAudio = false }
            do {
                let result = try await AudioAnalysis.analyze(url: project.edit.source)
                try Task.checkCancellation()
                analysis = result
                if project.removePauses { rebuild(immediate: true) }
            } catch {
                if !Task.isCancelled { report(error.localizedDescription) }
            }
        }
    }

    private func rebuild(immediate: Bool = false) {
        previewTask?.cancel()
        let source = sourceTime
        let updated = project.timeline(pauses: analysis?.silences ?? [])
        let refresh =
            loaded.map {
                $0.source == updated.source && $0.duration == updated.duration && $0.cuts == updated.cuts
                    && $0.capture == updated.capture && $0.speeds == updated.speeds && $0.audio == updated.audio
                    && $0.voiceovers == updated.voiceovers
            } ?? false
        edit = updated
        if !refresh {
            pause()
            preparing = true
        } else {
            preparing = false
        }
        time = min(edit.outputTime(at: source), max(0, duration - 0.04))
        previewTask = Task {
            do {
                if !immediate { try await Task.sleep(for: .milliseconds(refresh ? 110 : 180)) }
                if refresh, let current = player.currentItem {
                    try await Renderer.updateVideo(current, edit: updated)
                    try Task.checkCancellation()
                    loaded = updated
                    if !playing { seek(time) }
                    return
                }
                let item = try await Renderer.playerItem(for: updated)
                try Task.checkCancellation()
                playerStatus = item.observe(\.status, options: [.new]) { [weak self] item, _ in
                    Task { @MainActor in
                        if item.status == .failed, self?.player.currentItem === item {
                            self?.report(item.error?.localizedDescription ?? L("Preview failed. Try another movie."))
                        }
                    }
                }
                player.replaceCurrentItem(with: item)
                loaded = updated
                preparing = false
                seek(time)
            } catch {
                guard !Task.isCancelled else { return }
                preparing = false
                loaded = nil
                report(error.localizedDescription)
            }
        }
    }

    func togglePlay() {
        guard !preparing else { return }
        scrubbing = false
        if player.timeControlStatus == .paused {
            if time >= duration - 0.05 { seek(0) }
            player.play()
        } else {
            pause()
        }
    }

    func pause() { player.pause() }

    func seek(_ position: Double, dragging: Bool = false) {
        guard position.isFinite else { return }
        scrubbing = dragging
        time = min(max(0, position), duration)
        guard !preparing else { return }
        let tolerance = dragging ? CMTime(seconds: 0.16, preferredTimescale: 600) : .zero
        player.seek(
            to: CMTime(seconds: time, preferredTimescale: 60000), toleranceBefore: tolerance, toleranceAfter: tolerance)
    }

    func trim(start: Bool, to value: Double) {
        guard value.isFinite else { return }
        var change = project
        let length = min(change.edit.duration, 0.25)
        if start {
            change.start = min(change.end - length, max(0, value))
        } else {
            change.end = max(change.start + length, min(change.edit.duration, value))
        }
        // Test the visible timeline before rebuilding. A range containing only
        // previous cuts would otherwise trigger the empty-edit fallback and
        // bring back the rejected take.
        let visible = edit.outputTime(at: change.end) - edit.outputTime(at: change.start)
        guard visible + 0.000_001 >= min(0.25, duration) else { return }
        project = change
        seek(start ? 0 : max(0, duration - 0.05))
    }

    func split() {
        let point = sourceTime
        let old = project.splits ?? []
        guard point > project.start + 0.03, point < project.end - 0.03,
            !old.contains(where: { abs(point - $0) < 0.03 })
        else { return }
        project.splits = (old + [point]).sorted()
        selection = segment(at: point)
    }

    func segment(at source: Double) -> TimeSpan? {
        guard source >= project.start, source <= project.end else { return nil }
        let boundaries = (project.splits ?? []) + (project.manualCuts ?? []).flatMap { [$0.start, $0.end] }
        let lower = max(project.start, boundaries.filter { $0 <= source }.max() ?? project.start)
        let upper = min(project.end, boundaries.filter { $0 > source }.min() ?? project.end)
        guard upper > lower else { return nil }
        return .init(start: lower, end: upper)
    }

    func deleteSelection() {
        guard let selection else { return }
        deleteRange(selection)
    }

    func deleteRange(_ range: TimeSpan) {
        var candidate = project
        let removed = edit.outputTime(at: range.end) - edit.outputTime(at: range.start)
        guard removed > 0.001, duration - removed + 0.000_001 >= min(0.25, duration),
            candidate.removeRange(range)
        else {
            report(L("Choose a range that leaves some video to play."))
            return
        }
        project = candidate
        selection = nil
        seek(edit.outputTime(at: range.start))
    }

    func restoreSelection() {
        if let selection { project.restoreRange(selection) }
    }

    func copySelection() {
        guard let selection, !copying else { return }
        var clip = edit
        clip.cuts += [.init(start: 0, end: selection.start), .init(start: selection.end, end: clip.duration)]
        guard clip.outputDuration > 0.03 else {
            report(L("This range contains no retained video."))
            return
        }
        copying = true
        copied = false
        copyTask?.cancel()
        copyTask = Task {
            let folder = FileManager.default.temporaryDirectory.appending(
                path: "Screenly-Clips", directoryHint: .isDirectory)
            let url = folder.appending(path: "Screenly-\(UUID().uuidString).mp4")
            defer { copying = false }
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try await Renderer.export(clip, to: url) { _ in }
                try Task.checkCancellation()
                NSPasteboard.general.clearContents()
                guard NSPasteboard.general.writeObjects([url as NSURL]) else { throw CocoaError(.fileWriteUnknown) }
                copied = true
            } catch {
                try? FileManager.default.removeItem(at: url)
                if !Task.isCancelled { report(error.localizedDescription) }
            }
        }
    }

    func previewFullScreen() {
        guard !preparing else { return }
        if previewWindow == nil { previewWindow = PreviewFullscreen() }
        previewWindow?.show(player)
    }

    /// Group only repeated slider drags or typing in the same kind of control.
    /// Discrete cuts and AI actions are always independently undoable.
    private func updateHistory(previous: Project) {
        guard !restoring else { return }
        let now = Date()
        let group: String?
        if previous.start != project.start {
            group = "start"
        } else if previous.end != project.end {
            group = "end"
        } else if previous.edit.keyframes?.count == project.edit.keyframes?.count,
            previous.edit.keyframes != project.edit.keyframes
        {
            group = "zoom"
        } else if previous.edit.style != project.edit.style {
            group = "style"
        } else if previous.edit.audio != project.edit.audio {
            group = "audio"
        } else if previous.edit.captions.count == project.edit.captions.count,
            previous.semantic == project.semantic, previous.edit.captions != project.edit.captions,
            let row = previous.edit.captions.indices.first(where: {
                previous.edit.captions[$0] != project.edit.captions[$0]
            })
        {
            group = "caption-\(row)"
        } else if let before = previous.guide, let after = project.guide,
            before.steps.map(\.id) == after.steps.map(\.id), before != after
        {
            let changed = before.steps.indices.filter { before.steps[$0] != after.steps[$0] }
            if changed.isEmpty {
                group = "guide-title"
            } else if changed.count == 1, let i = changed.first,
                before.steps[i].text != after.steps[i].text, before.title == after.title
            {
                group = "guide-step-\(i)"
            } else {
                group = nil
            }
        } else {
            group = nil
        }
        if group == nil || mergeGroup != group || now.timeIntervalSince(lastChange) > 0.55 {
            undoStack.append(previous)
            if undoStack.count > 64 { undoStack.removeFirst() }
        }
        if now.timeIntervalSince(lastCheckpoint) > 300, checkpointCandidate == nil {
            checkpointCandidate = previous
        }
        mergeGroup = group
        lastChange = now
        redoStack.removeAll()
        copied = false
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(project)
        restore(previous)
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(project)
        restore(next)
    }

    private func restore(_ saved: Project) {
        selection = nil
        mergeGroup = nil
        restoring = true
        project = saved
        restoring = false
    }

    func saveVersion() {
        checkpointCandidate = project
        save()
    }

    func restoreVersion(_ version: ProjectVersion) {
        do {
            let saved = try Project.load(from: version.id, movie: edit.source, duration: edit.duration)
            saveVersion()
            selection = nil
            mergeGroup = nil
            project = saved
        } catch { report(error.localizedDescription) }
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task {
            do { try await Task.sleep(for: .milliseconds(450)) } catch { return }
            save()
        }
    }

    func save() {
        guard !closed else { return }
        do {
            try project.save(to: file)
            if let checkpointCandidate {
                try ProjectStore.checkpoint(checkpointCandidate, for: file)
                self.checkpointCandidate = nil
                lastCheckpoint = Date()
                versions = try ProjectStore.versions(for: file)
            }
        } catch {
            report(L("Screenly could not save edits. ") + error.localizedDescription)
        }
    }

    func close() {
        saveTask?.cancel()
        audioTask?.cancel()
        previewTask?.cancel()
        copyTask?.cancel()
        previewWindow?.close()
        previewWindow = nil
        save()
        closed = true
        if let ticker {
            player.removeTimeObserver(ticker)
            self.ticker = nil
        }
        playerStatus = nil
        playback = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
    }
}
