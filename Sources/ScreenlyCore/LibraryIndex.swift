import Foundation

/// Local filing preferences are independent of the project's undo history and media.
public struct Filing: Codable, Equatable, Sendable {
    public var favorite = false
    public var collection = ""
    public var tags: [String] = []
    public init() {}

    public mutating func update(collection: String, tags: String) {
        self.collection = String(collection.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        var seen = Set<String>()
        self.tags = tags.components(separatedBy: CharacterSet(charactersIn: ",\u{FF0C}\u{3001}"))
            .map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(48)) }
            .filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
            .prefix(24).map { $0 }
    }

    private static func location(_ file: URL) -> URL {
        file.deletingLastPathComponent().appending(path: "Organization", directoryHint: .isDirectory)
            .appending(path: file.lastPathComponent)
    }

    public func save(for file: URL) throws {
        let url = Self.location(file)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }

    public static func read(for file: URL) -> Self {
        (try? JSONDecoder().decode(Self.self, from: Data(contentsOf: location(file)))) ?? Self()
    }
}

public struct LibraryProject: Identifiable, Sendable {
    public let entry: ProjectEntry
    public var id: URL { entry.id }
    public var filing: Filing
    public let stepCount: Int
    private let index: String

    /// Keep only text in the search index. Pointer tracks and media are loaded on demand.
    private struct Content: Decodable {
        struct Text: Decodable { let text: String }
        struct Track: Decodable { let captions: [Text]? }
        struct Guide: Decodable {
            let title: String
            let steps: [Text]
        }
        let edit: Track?
        let captions: [Text]?
        let notes: String?
        let guide: Guide?
        let languages: [String: Content]?
        var text: [String] {
            [notes ?? "", guide?.title ?? ""] + (edit?.captions ?? captions ?? []).map(\.text)
                + (guide?.steps ?? []).map(\.text)
        }
    }

    init(_ entry: ProjectEntry) {
        self.entry = entry
        filing = Filing.read(for: entry.id)
        let data = try? JSONDecoder().decode(Content.self, from: Data(contentsOf: entry.id, options: .mappedIfSafe))
        stepCount = data?.guide?.steps.count ?? 0
        var fields = [entry.movie.lastPathComponent]
        fields += data?.text ?? []
        if let tracks = data?.languages { for track in tracks.values { fields += track.text } }
        index = fields.joined(separator: "\n")
    }

    public func matches(_ query: String) -> Bool {
        query.split(whereSeparator: \.isWhitespace).allSatisfy { word in
            let term = String(word)
            return index.localizedStandardContains(term) || filing.collection.localizedStandardContains(term)
                || filing.tags.contains { $0.localizedStandardContains(term) }
        }
    }
    public static func recent(in root: URL) throws -> [Self] {
        guard FileManager.default.fileExists(atPath: root.path) else { return [] }
        return try ProjectStore.recent(in: root).map { entry in
            try Task.checkCancellation()
            return Self(entry)
        }
    }
}
