import AVFoundation
import Foundation

/// Journal only finalized takes. A crash while the next stream is recording
/// leaves previous ordering, device offsets and edit decisions intact.
struct TakeJournal: Codable, Sendable {
    struct Entry: Codable, Sendable {
        var id: UUID
        var offset: Double
        var hasDevices: Bool
        var clicks: [PointerSample]
        var motion: [PointerSample]
    }

    let entries: [Entry]
    let metadata: CaptureMetadata
    let retakes: [TimeSpan]
    static let name = "Finalized.json"

    static func write(_ clips: [CaptureSegment], metadata: CaptureMetadata, retakes: [TimeSpan], in folder: URL) throws
    {
        let entries = try clips.map { clip in
            guard let id = UUID(uuidString: clip.movie.deletingPathExtension().lastPathComponent) else {
                throw CaptureIssue.missing
            }
            return Entry(
                id: id, offset: clip.offset, hasDevices: clip.devices != nil, clicks: clip.clicks, motion: clip.motion)
        }
        let journal = TakeJournal(entries: entries, metadata: metadata, retakes: retakes)
        try JSONEncoder().encode(journal).write(to: folder.appendingPathComponent(name), options: .atomic)
    }

    static func clear(in folder: URL) {
        try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
    }
}

public struct RecoverableRecording: Identifiable, Sendable {
    public let id: URL
    public let folder: URL
    public let date: Date
    public var count: Int { journal.entries.count }
    private let journal: TakeJournal

    private static func mediaFile(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        else { return false }
        return values.isRegularFile == true && values.isSymbolicLink == false && (values.fileSize ?? 0) > 0
    }

    /// Also recognize pre-journal recordings and the most recent, uncommitted
    /// take. Offer each orphan separately to avoid guessing its order.
    public static func discover(in root: URL) async throws -> [Self] {
        let fm = FileManager.default
        var recordings = [Self]()
        let folders = try fm.contentsOfDirectory(
            at: root, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey], options: .skipsHiddenFiles)
        for folder in folders where folder.pathExtension == "takes" {
            try Task.checkCancellation()
            guard
                let properties = try? folder.resourceValues(forKeys: [
                    .isDirectoryKey, .isSymbolicLinkKey, .creationDateKey,
                ]),
                properties.isDirectory == true, properties.isSymbolicLink == false,
                let files = try? fm.contentsOfDirectory(
                    at: folder, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
                    options: .skipsHiddenFiles)
            else { continue }
            let date = properties.creationDate ?? .distantPast
            let url = folder.appendingPathComponent(TakeJournal.name)
            var used = Set<UUID>()
            if mediaFile(url), let data = try? Data(contentsOf: url),
                let journal = try? JSONDecoder().decode(TakeJournal.self, from: data),
                !journal.entries.isEmpty, Set(journal.entries.map(\.id)).count == journal.entries.count,
                journal.entries.allSatisfy({ mediaFile(folder.appendingPathComponent($0.id.uuidString + ".mp4")) })
            {
                recordings.append(Self(id: url, folder: folder, date: date, journal: journal))
                used = Set(journal.entries.map(\.id))
            }
            for movie in files where movie.pathExtension == "mp4" {
                guard let id = UUID(uuidString: movie.deletingPathExtension().lastPathComponent), !used.contains(id),
                    mediaFile(movie)
                else { continue }
                let side = movie.deletingPathExtension().appendingPathExtension("mov")
                let entry = TakeJournal.Entry(id: id, offset: 0, hasDevices: mediaFile(side), clicks: [], motion: [])
                let journal = TakeJournal(entries: [entry], metadata: CaptureMetadata(), retakes: [])
                recordings.append(Self(id: movie, folder: folder, date: date, journal: journal))
            }
        }
        return recordings.sorted { $0.date > $1.date }
    }

    /// Joining can move a single source. Stage only fresh copies and never
    /// reuse or delete anything in the interrupted capture directory.
    public func recover(into root: URL, screenOnly: Bool = false) async throws -> Project {
        let fm = FileManager.default
        guard try folder.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false else {
            throw CaptureIssue.missing
        }
        let stage = root.appending(path: ".recovery-\(UUID().uuidString)", directoryHint: .isDirectory)
        try fm.createDirectory(at: stage, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? fm.removeItem(at: stage) }
        var clips = [CaptureSegment]()
        var clicks = [PointerSample]()
        var motion = [PointerSample]()
        var current = 0.0
        var audio = false
        var camera = false
        for entry in journal.entries {
            try Task.checkCancellation()
            func copy(_ ext: String) throws -> URL {
                let file = folder.appendingPathComponent(entry.id.uuidString + "." + ext)
                guard Self.mediaFile(file) else { throw CaptureIssue.missing }
                let result = stage.appendingPathComponent(file.lastPathComponent)
                try fm.copyItem(at: file, to: result)
                guard Self.mediaFile(result) else { throw CaptureIssue.missing }
                return result
            }
            let screen = try copy("mp4")
            let duration = try await CaptureSegments.duration(of: screen)
            let devices = entry.hasDevices && !screenOnly ? try copy("mov") : nil
            if let devices {
                let asset = AVURLAsset(url: devices)
                if try await !asset.loadTracks(withMediaType: .audio).isEmpty { audio = true }
                if try await !asset.loadTracks(withMediaType: .video).isEmpty { camera = true }
                guard audio || camera else { throw CaptureIssue.device }
            }
            clips.append(
                CaptureSegment(
                    movie: screen, devices: devices, offset: entry.offset, duration: duration, clicks: entry.clicks,
                    motion: entry.motion))
            func shift(_ p: PointerSample) -> PointerSample {
                PointerSample(time: current + min(p.time, duration), x: p.x, y: p.y)
            }
            clicks += entry.clicks.map(shift)
            motion += entry.motion.map(shift)
            current += duration
        }
        let movie = stage.appendingPathComponent("Recovered.mp4")
        var metadata = journal.metadata
        metadata.camera = try await CaptureSegments.join(clips, microphone: audio, camera: camera, to: movie)
        let duration = try await CaptureSegments.duration(of: movie)
        let result = root.appending(path: "Recovered \(UUID().uuidString.prefix(8))", directoryHint: .isDirectory)
        let output = result.appendingPathComponent(result.lastPathComponent + ".mp4")
        try fm.moveItem(at: movie, to: stage.appendingPathComponent(output.lastPathComponent))
        if let url = metadata.camera { metadata.camera = result.appendingPathComponent(url.lastPathComponent) }
        var project = Project(edit: Edit(source: output, duration: duration, clicks: clicks, motion: motion))
        project.edit.capture = metadata
        for span in journal.retakes {
            project.removeRange(TimeSpan(start: max(0, span.start), end: min(duration, span.end)))
        }
        for clip in clips {
            if fm.fileExists(atPath: clip.movie.path) { try fm.removeItem(at: clip.movie) }
            if let side = clip.devices { try fm.removeItem(at: side) }
        }
        try Task.checkCancellation()
        try fm.moveItem(at: stage, to: result)
        return project
    }
}
