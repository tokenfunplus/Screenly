import Foundation

public struct ProjectEntry: Identifiable, Sendable {
    public let id: URL
    public let movie: URL
    public let modified: Date
    public let duration: Double
    public let current: Bool
}

public struct ProjectVersion: Identifiable, Sendable {
    public let id: URL
    public let modified: Date
}

public enum ProjectStore {
    public static func folder() throws -> URL {
        try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true
        ).appending(path: "Screenly/Projects", directoryHint: .isDirectory)
    }

    private struct Header: Decodable {
        let edit: Source
        struct Source: Decodable {
            let source: URL
            let duration: Double
        }
    }

    /// Never follow a source from imported project JSON. Only show local media
    /// with the same file identity Screenly used when creating the edit.
    public static func recent(in folder: URL) throws -> [ProjectEntry] {
        let urls = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles])
        let entries = urls.compactMap { url -> ProjectEntry? in
            guard url.pathExtension == "json", url.deletingPathExtension().lastPathComponent.count == 64,
                let header = try? JSONDecoder().decode(Header.self, from: Data(contentsOf: url)),
                header.edit.duration.isFinite, header.edit.duration > 0,
                header.edit.source.isFileURL, (header.edit.source.host ?? "").isEmpty
            else { return nil }
            let movie = header.edit.source
            let modified = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            return ProjectEntry(
                id: url, movie: movie, modified: modified ?? .distantPast, duration: header.edit.duration,
                current: (try? Project.file(for: movie).lastPathComponent) == url.lastPathComponent)
        }
        return entries.sorted { $0.modified > $1.modified }
    }

    static func versionFolder(for file: URL) -> URL {
        file.deletingLastPathComponent()
            .appending(path: "Versions", directoryHint: .isDirectory)
            .appending(path: file.deletingPathExtension().lastPathComponent, directoryHint: .isDirectory)
    }

    public static func versions(for file: URL) throws -> [ProjectVersion] {
        let folder = versionFolder(for: file)
        guard FileManager.default.fileExists(atPath: folder.path) else { return [] }
        let urls = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles])
        return urls.compactMap { url -> ProjectVersion? in
            let name = url.deletingPathExtension().lastPathComponent
            guard url.pathExtension == "json", name.hasPrefix("version-"),
                UUID(uuidString: String(name.dropFirst(8))) != nil,
                let date = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            else { return nil }
            return ProjectVersion(id: url, modified: date)
        }.sorted { $0.modified > $1.modified }
    }

    /// Store a bounded history of metadata. A version never copies the movie.
    public static func checkpoint(_ project: Project, for file: URL) throws {
        let url = versionFolder(for: file).appending(path: "version-\(UUID().uuidString).json")
        try project.save(to: url)
        for version in try versions(for: file).dropFirst(12) {
            try FileManager.default.removeItem(at: version.id)
        }
    }
}
