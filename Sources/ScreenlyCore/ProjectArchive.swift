import AVFoundation
import Foundation

/// A portable directory containing the active edit, every localization and the files they depend on.
/// Only a media identifier travels in JSON. Restoring never opens paths supplied by the archive.
public enum ProjectArchive {
    private static let manifest = "Project.json"

    private static func mapMedia(_ project: inout Project, using resolve: (URL) throws -> URL) throws {
        project.edit.source = try resolve(project.edit.source)
        if let camera = project.edit.capture?.camera { project.edit.capture?.camera = try resolve(camera) }
        project.edit.style.wallpaper = try project.edit.style.wallpaper.map(resolve)
        project.edit.style.watermark = try project.edit.style.watermark.map(resolve)
        func remap(_ voices: [Voiceover]?) throws -> [Voiceover]? {
            try voices?.map {
                Voiceover(url: try resolve($0.url), start: $0.start, end: $0.end)
            }
        }
        project.edit.voiceovers = try remap(project.edit.voiceovers)
        if var languages = project.languages {
            for key in languages.keys {
                guard var version = languages[key] else { continue }
                version.voiceovers = try remap(version.voiceovers)
                languages[key] = version
            }
            project.languages = languages
        }
    }

    public static func write(_ project: Project, to directory: URL) async throws {
        let fm = FileManager.default
        guard directory.isFileURL, !fm.fileExists(atPath: directory.path) else {
            throw CocoaError(.fileWriteFileExists)
        }
        let stage = directory.deletingLastPathComponent().appending(
            path: ".screenly-\(UUID().uuidString)", directoryHint: .isDirectory)
        try fm.createDirectory(at: stage, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? fm.removeItem(at: stage) }
        var copy = project
        var media = [URL: URL]()
        try mapMedia(&copy) { source in
            try Task.checkCancellation()
            guard source.isFileURL, (source.host ?? "").isEmpty else { throw CocoaError(.fileReadUnsupportedScheme) }
            let file = source.resolvingSymlinksInPath()
            if let existing = media[file] { return existing }
            let ext = file.pathExtension.lowercased()
            let name = UUID().uuidString + "." + (ext.wholeMatch(of: #/[a-z0-9]{1,12}/#) != nil ? ext : "bin")
            guard try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true,
                let token = URL(string: "screenly-asset:" + name)
            else { throw CocoaError(.fileReadCorruptFile) }
            try fm.copyItem(at: file, to: stage.appendingPathComponent(name))
            media[file] = token
            return token
        }
        try copy.save(to: stage.appendingPathComponent(manifest))
        try Task.checkCancellation()
        try fm.moveItem(at: stage, to: directory)
    }

    private static func verified(_ url: URL) throws -> URL {
        let attrs = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard attrs.isSymbolicLink == false, attrs.isRegularFile == true else { throw CocoaError(.fileReadCorruptFile) }
        return url
    }

    public static func restore(from directory: URL, into destination: URL) async throws -> Project {
        let fm = FileManager.default
        guard directory.isFileURL, destination.isFileURL else { throw CocoaError(.fileReadUnsupportedScheme) }
        let file = try verified(directory.appendingPathComponent(manifest))
        let contents = try Data(contentsOf: file)
        var project = try JSONDecoder().decode(Project.self, from: contents)
        let output = destination.appending(path: "Restored \(UUID().uuidString.prefix(8))", directoryHint: .isDirectory)
        try fm.createDirectory(at: output, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        var done = false
        defer { if !done { try? fm.removeItem(at: output) } }
        var media = [URL: URL]()
        let movieToken = project.edit.source
        try mapMedia(&project) { token in
            try Task.checkCancellation()
            if let existing = media[token] { return existing }
            let value = token.absoluteString
            guard let match = value.wholeMatch(of: #/screenly-asset:([0-9a-fA-F\-]{36}\.[a-z0-9]{1,12})/#),
                UUID(uuidString: String(match.1.prefix(36))) != nil
            else { throw CocoaError(.fileReadCorruptFile) }
            let name = String(match.1)
            let source = try verified(directory.appendingPathComponent(name))
            let result =
                token == movieToken
                ? output.appendingPathComponent(output.lastPathComponent).appendingPathExtension(source.pathExtension)
                : output.appendingPathComponent(name)
            try fm.copyItem(at: source, to: result)
            _ = try verified(result)
            media[token] = result
            return result
        }
        let duration = try await CaptureSegments.duration(of: project.edit.source)
        let validation = output.appendingPathComponent(manifest)
        try project.save(to: validation)
        let restored = try Project.load(from: validation, movie: project.edit.source, duration: duration)
        try fm.removeItem(at: validation)
        try Task.checkCancellation()
        done = true
        return restored
    }
}
