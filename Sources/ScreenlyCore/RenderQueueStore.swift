import Foundation

/// Only the app's private queue is restored on launch. It is never part of a project archive.
public struct RenderQueueStore: Sendable {
    public let directory: URL
    private var file: URL { directory.appending(path: "Exports.json") }

    public init(directory: URL) {
        self.directory = directory
    }

    public static func local() throws -> Self {
        Self(
            directory: try ProjectStore.folder().deletingLastPathComponent()
                .appending(path: "Queue", directoryHint: .isDirectory))
    }

    private struct Snapshot<Entry: Codable>: Codable {
        let version: Int
        let entries: [Entry]
    }

    public func restore<Entry: Codable>(_ type: Entry.Type) throws -> [Entry] {
        guard FileManager.default.fileExists(atPath: file.path) else { return [] }
        let info = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard info.isRegularFile == true, info.isSymbolicLink == false else { throw CocoaError(.fileReadCorruptFile) }
        let snapshot = try JSONDecoder().decode(Snapshot<Entry>.self, from: Data(contentsOf: file))
        guard snapshot.version == 1 else { throw CocoaError(.fileReadUnknown) }
        return snapshot.entries
    }

    public func save<Entry: Codable>(_ entries: [Entry]) throws {
        let files = FileManager.default
        if entries.isEmpty {
            if files.fileExists(atPath: file.path) {
                guard try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
                    throw CocoaError(.fileWriteUnknown)
                }
                try files.removeItem(at: file)
            }
            return
        }
        try files.createDirectory(
            at: directory, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        let data = try JSONEncoder().encode(Snapshot(version: 1, entries: entries))
        try data.write(to: file, options: .atomic)
        try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }
}

/// A replacement with a matching timestamp can still be a different file.
public struct MediaRevision: Codable, Sendable, Equatable {
    private let modified: Date
    private let bytes: UInt64
    private let fileID: UInt64

    public init?(_ url: URL) {
        guard url.isFileURL, (url.host ?? "").isEmpty,
            let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
            attributes[.type] as? FileAttributeType == .typeRegular,
            let date = attributes[.modificationDate] as? Date,
            let size = attributes[.size] as? NSNumber,
            let identifier = attributes[.systemFileNumber] as? NSNumber
        else { return nil }
        modified = date
        bytes = size.uint64Value
        fileID = identifier.uint64Value
    }
}
