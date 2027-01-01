import Foundation
import ScreenlyCore

/// Immutable queue entries preserve the requested version, even if the user changes projects.
struct RenderDelivery: Identifiable, Sendable {
    let id = UUID()
    let edit: Edit
    let ext: String
    let url: URL
    let options: DeliveryOptions
    private let existing: Date?

    init(edit: Edit, ext: String, url: URL, options: DeliveryOptions) {
        self.edit = edit
        self.ext = ext
        self.url = url
        self.options = options
        existing = Self.revision(url)
    }

    private static func revision(_ file: URL) -> Date? {
        var current = file
        current.removeAllCachedResourceValues()
        return try? current.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }

    static func valid(_ jobs: [RenderDelivery]) -> Bool {
        var protectedFiles = jobs.flatMap { job in
            [job.edit.source, job.edit.capture?.camera, job.edit.style.wallpaper, job.edit.style.watermark].compactMap {
                $0
            }
                + (job.edit.voiceovers ?? []).map(\.url)
        }
        for job in jobs {
            let target = job.url.resolvingSymlinksInPath().standardizedFileURL
            let id = try? target.resourceValues(forKeys: [.fileResourceIdentifierKey]).fileResourceIdentifier
            for source in protectedFiles {
                if target == source.resolvingSymlinksInPath().standardizedFileURL { return false }
                if let id,
                    let sourceID = try? source.resourceValues(forKeys: [.fileResourceIdentifierKey])
                        .fileResourceIdentifier,
                    id.isEqual(sourceID)
                {
                    return false
                }
            }
            protectedFiles.append(job.url)
        }
        return true
    }

    func write(progress: @escaping @Sendable (Double) -> Void) async throws {
        let files = FileManager.default
        let staging = url.deletingLastPathComponent().appendingPathComponent(".screenly-\(id.uuidString).\(ext)")
        defer { try? files.removeItem(at: staging) }
        if ext == "srt" {
            try edit.subtitles.write(to: staging, atomically: true, encoding: .utf8)
        } else {
            try await Renderer.export(edit, to: staging, options: options, progress: progress)
        }
        try Task.checkCancellation()
        if files.fileExists(atPath: url.path) {
            guard let existing,
                existing == Self.revision(url),
                Self.valid([self])
            else { throw CocoaError(.fileWriteFileExists) }
            _ = try files.replaceItemAt(url, withItemAt: staging)
        } else {
            try files.moveItem(at: staging, to: url)
        }
    }
}
