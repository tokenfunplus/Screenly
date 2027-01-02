import Foundation
import ScreenlyCore

enum DeliveryError: LocalizedError {
    case inputsChanged

    var errorDescription: String? {
        L("An input is missing or changed. Check the edit and queue a new version.")
    }
}

/// Immutable queue entries preserve the requested version, even if the user changes projects.
struct RenderDelivery: Identifiable, Codable, Sendable {
    let id: UUID
    let edit: Edit
    let ext: String
    private(set) var url: URL
    let options: DeliveryOptions
    private var existing: MediaRevision?
    private let inputs: [MediaRevision?]

    init(edit: Edit, ext: String, url: URL, options: DeliveryOptions) {
        id = UUID()
        self.edit = edit
        self.ext = ext
        self.url = url
        self.options = options
        existing = MediaRevision(url)
        inputs = Self.revisions(edit: edit, ext: ext)
    }

    private static func files(_ edit: Edit, includeCamera: Bool = true) -> [URL] {
        [edit.source, includeCamera ? edit.capture?.camera : nil, edit.style.wallpaper, edit.style.watermark].compactMap
        { $0 }
            + (edit.voiceovers ?? []).map(\.url)
    }

    private static func revisions(edit: Edit, ext: String) -> [MediaRevision?] {
        // A subtitle export is self-contained. All other exports depend on external files.
        if ext == "srt" { return [] }
        return files(edit, includeCamera: edit.style.showCamera != false).map {
            MediaRevision($0.resolvingSymlinksInPath())
        }
    }

    static func valid(_ jobs: [RenderDelivery]) -> Bool {
        let protectedFiles = jobs.flatMap { files($0.edit) }
        guard Set(jobs.map(\.id)).count == jobs.count,
            (protectedFiles + jobs.map(\.url)).allSatisfy({
                $0.isFileURL && ($0.host ?? "").isEmpty && $0.path.hasPrefix("/")
            })
        else { return false }
        var paths = Set<String>()
        var identities = Set<NSObject>()
        func insert(_ url: URL) -> Bool {
            let file = url.resolvingSymlinksInPath().standardizedFileURL
            let newPath = paths.insert(file.path).inserted
            if let id = try? file.resourceValues(forKeys: [.fileResourceIdentifierKey]).fileResourceIdentifier,
                let object = id as? NSObject
            {
                return identities.insert(object).inserted && newPath
            }
            return newPath
        }
        for source in protectedFiles { _ = insert(source) }
        return jobs.allSatisfy { job in
            ["mp4", "gif", "srt"].contains(job.ext) && job.url.pathExtension.lowercased() == job.ext
                && job.edit.duration > 0 && job.edit.duration < Double(Int32.max)
                && job.edit.outputDuration > 0 && job.edit.outputDuration < Double(Int32.max)
                && insert(job.url)
        }
    }

    func redirected(to url: URL) -> Self {
        var copy = self
        copy.url = url
        copy.existing = MediaRevision(url)
        return copy
    }

    func checkInputs() throws {
        guard !inputs.contains(nil), inputs == Self.revisions(edit: edit, ext: ext) else {
            throw DeliveryError.inputsChanged
        }
    }

    private func checkDestination() throws {
        guard Self.valid([self]), existing == MediaRevision(url),
            existing != nil || !FileManager.default.fileExists(atPath: url.path)
        else { throw CocoaError(.fileWriteFileExists) }
    }

    func write(progress: @escaping @Sendable (Double) -> Void) async throws {
        try Task.checkCancellation()
        try checkDestination()
        try checkInputs()
        let files = FileManager.default
        let directory = url.deletingLastPathComponent()
            .appending(path: ".screenly-\(UUID().uuidString)", directoryHint: .isDirectory)
        try files.createDirectory(
            at: directory, withIntermediateDirectories: false,
            attributes: [.posixPermissions: 0o700])
        defer { try? files.removeItem(at: directory) }
        let staging = directory.appending(path: "Output." + ext)
        if ext == "srt" {
            try edit.subtitles.write(to: staging, atomically: true, encoding: .utf8)
        } else {
            try await Renderer.export(edit, to: staging, options: options, progress: progress)
        }
        // Rendering can take minutes. Recheck both ends before publishing the staged file.
        try Task.checkCancellation()
        try checkInputs()
        try checkDestination()
        if existing != nil {
            _ = try files.replaceItemAt(url, withItemAt: staging)
        } else {
            try files.moveItem(at: staging, to: url)
        }
    }
}
