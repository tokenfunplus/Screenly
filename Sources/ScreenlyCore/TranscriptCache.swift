import CryptoKit
import Foundation

/// Store only completed clip transcripts. The hash includes the media revision,
/// recognition settings and chunk boundaries. Neither PCM nor grants go to disk.
struct TranscriptCache {
    let folder: URL

    static func directory(for input: URL) throws -> URL {
        let path = input.resolvingSymlinksInPath().path
        guard !path.hasPrefix("/private/tmp/"),
            !path.hasPrefix(FileManager.default.temporaryDirectory.resolvingSymlinksInPath().path + "/")
        else { throw CocoaError(.fileReadUnsupportedScheme) }
        return try FileManager.default.url(
            for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        .appending(path: "Screenly", directoryHint: .isDirectory)
    }

    init(url: URL, model: String, language: String, root: URL? = nil) throws {
        let project = try Project.file(for: url)
        let key = "v1|\(project.lastPathComponent)|\(model)|\(language)"
        let digest = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        let base = try root ?? Self.directory(for: url).appendingPathComponent("Transcripts")
        folder = base.appendingPathComponent(digest)
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
    }

    func file(_ start: Double, _ end: Double) -> URL {
        folder.appendingPathComponent("\(Int((start * 16000).rounded()))-\(Int((end * 16000).rounded())).json")
    }

    func load(start: Double, end: Double) -> Caption? {
        guard let data = try? Data(contentsOf: file(start, end)), data.count <= 2 << 20,
            let cue = try? JSONDecoder().decode(Caption.self, from: data), cue.start == start, cue.end == end,
            cue.words == nil || cue.alignedWords != nil
        else { return nil }
        return cue
    }

    func save(_ cue: Caption) {
        try? JSONEncoder().encode(cue).write(to: file(cue.start, cue.end), options: .atomic)
    }
}
