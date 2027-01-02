import AppKit
import ScreenlyCore
import UniformTypeIdentifiers

struct RenderTiming {
    private let started = ProcessInfo.processInfo.systemUptime

    func estimate(_ progress: Double) -> Double? {
        Self.remaining(progress: progress, elapsed: ProcessInfo.processInfo.systemUptime - started)
    }

    static func remaining(progress: Double, elapsed: Double) -> Double? {
        guard progress.isFinite, progress >= 0.02, progress < 1, elapsed.isFinite, elapsed >= 1 else { return nil }
        return min(Double(Int32.max), (elapsed * (1 - progress) / progress).rounded(.up))
    }
}

extension Studio {
    func restoreQueue() {
        do {
            let saved = try RenderQueueStore.local().restore(RenderDelivery.self)
            guard RenderDelivery.valid(saved) else { throw CocoaError(.fileReadCorruptFile) }
            restoringQueue = true
            defer { restoringQueue = false }
            deliveries = saved
        } catch {
            deliveryFailure = L(
                "Could not restore the local export queue. Check your saved projects before exporting again.")
        }
    }

    func saveQueue() {
        guard !restoringQueue else { return }
        do {
            try RenderQueueStore.local().save(deliveries)
            if deliveries.isEmpty { deliveryFailure = nil }
        } catch {
            deliveryFailure = L("Could not save the queue. Check available space before quitting Screenly.")
        }
    }

    func startQueue() {
        guard queueWorker == nil, !running, phase == .idle, let first = deliveries.first else { return }
        guard RenderDelivery.valid(deliveries) else {
            deliveryFailure = L("Choose a different name to preserve the original movie.")
            return
        }
        if panel == .export { panel = nil }
        deliveryFailure = nil
        exported = nil
        backgroundJob = first.id
        // Only process the explicit selection. A later addition waits for the next run.
        let batch = deliveries.map(\.id)
        queueWorker = Task(priority: .utility) { [weak self] in
            guard let self else { return }
            defer {
                self.backgroundJob = nil
                self.backgroundProgress = 0
                self.backgroundETA = nil
                self.queueWorker = nil
            }
            for id in batch {
                guard !Task.isCancelled else { return }
                guard let entry = self.deliveries.first(where: { $0.id == id }) else { continue }
                self.backgroundJob = id
                self.backgroundProgress = 0
                self.backgroundETA = nil
                let timing = RenderTiming()
                do {
                    try await entry.write { [weak self] value in
                        Task { @MainActor in
                            guard let self, self.backgroundJob == id, value.isFinite,
                                value > self.backgroundProgress
                            else { return }
                            self.backgroundProgress = min(value, 1)
                            self.backgroundETA = timing.estimate(self.backgroundProgress)
                        }
                    }
                    // A cancellation after publication must not put a completed entry back in the queue.
                    self.deliveries.removeAll { $0.id == id }
                    self.exported = entry.url
                    if self.deliveryFailure != nil { return }
                } catch {
                    guard !Task.isCancelled, !(error is CancellationError) else { return }
                    let message =
                        (error as? CocoaError)?.code == .fileWriteFileExists
                        ? L("The destination changed. Choose another file and retry.")
                        : error.localizedDescription
                    self.deliveryFailure = localizedFormat(
                        "Could not export %@. %@", entry.url.lastPathComponent, message)
                    return
                }
            }
        }
    }

    func stopQueue() {
        queueWorker?.cancel()
    }

    func redirect(_ entry: RenderDelivery) {
        guard backgroundJob == nil, let window else { return }
        let picker = NSSavePanel()
        picker.allowedContentTypes = [UTType(filenameExtension: entry.ext) ?? .data]
        picker.nameFieldStringValue = entry.url.lastPathComponent
        picker.directoryURL = entry.url.deletingLastPathComponent()
        picker.beginSheetModal(for: window.attachedSheet ?? window) { [weak self] response in
            guard let self, response == .OK, let url = picker.url,
                self.backgroundJob == nil, let index = self.deliveries.firstIndex(where: { $0.id == entry.id })
            else { return }
            var jobs = self.deliveries
            jobs[index] = entry.redirected(to: url)
            guard RenderDelivery.valid(jobs) else {
                self.deliveryFailure = L("Choose a different name to preserve the original movie.")
                return
            }
            self.deliveryFailure = nil
            self.deliveries = jobs
        }
    }
}
