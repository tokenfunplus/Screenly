import AVFoundation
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
            scheduleSave()
            if oldValue.edit != project.edit || oldValue.start != project.start || oldValue.end != project.end
                || oldValue.removePauses != project.removePauses || oldValue.semantic != project.semantic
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
    private var saveTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?
    private var audioTask: Task<Void, Never>?
    private var ticker: Any?
    private var playerStatus: NSKeyValueObservation?
    private var playback: NSKeyValueObservation?
    private var closed = false

    init(project: Project, file: URL) {
        self.project = project
        self.file = file
        self.edit = project.timeline(pauses: [])
    }

    var duration: Double { edit.outputDuration }

    func start() {
        save()
        ticker = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 24), queue: .main) {
            [weak self] stamp in
            MainActor.assumeIsolated {
                guard let self, !self.preparing, stamp.seconds.isFinite else { return }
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
        let sourceTime = edit.sourceTime(at: time)
        pause()
        preparing = true
        edit = project.timeline(pauses: analysis?.silences ?? [])
        time = min(edit.outputTime(at: sourceTime), max(0, duration - 0.04))
        previewTask = Task {
            do {
                if !immediate { try await Task.sleep(for: .milliseconds(180)) }
                let item = try await Renderer.playerItem(for: edit)
                try Task.checkCancellation()
                playerStatus = item.observe(\.status, options: [.new]) { [weak self] item, _ in
                    Task { @MainActor in
                        if item.status == .failed, self?.player.currentItem === item {
                            self?.report(item.error?.localizedDescription ?? L("Preview failed. Try another movie."))
                        }
                    }
                }
                player.replaceCurrentItem(with: item)
                preparing = false
                seek(time)
            } catch {
                guard !Task.isCancelled else { return }
                preparing = false
                report(error.localizedDescription)
            }
        }
    }

    func togglePlay() {
        guard !preparing else { return }
        if player.timeControlStatus == .paused {
            if time >= duration - 0.05 { seek(0) }
            player.play()
        } else {
            pause()
        }
    }

    func pause() { player.pause() }

    func seek(_ position: Double) {
        time = min(max(0, position), duration)
        guard !preparing else { return }
        player.seek(to: CMTime(seconds: time, preferredTimescale: 60000), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func trim(start: Bool, to value: Double) {
        let length = min(project.edit.duration, 0.25)
        if start {
            project.start = min(project.end - length, max(0, value))
        } else {
            project.end = max(project.start + length, min(project.edit.duration, value))
        }
        seek(start ? 0 : max(0, duration - 0.05))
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
        do { try project.save(to: file) } catch {
            report(L("Screenly could not save edits. ") + error.localizedDescription)
        }
    }

    func close() {
        saveTask?.cancel()
        audioTask?.cancel()
        previewTask?.cancel()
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
