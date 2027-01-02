import Foundation

public enum LanguageExport {
    public static func write(
        _ project: Project, pauses: [TimeSpan], terms: [String], to folder: URL,
        options: DeliveryOptions = .init(), progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        let files = FileManager.default
        guard !files.fileExists(atPath: folder.path) else { throw CocoaError(.fileWriteFileExists) }
        let stage = folder.deletingLastPathComponent().appending(path: ".screenly-" + UUID().uuidString)
        try files.createDirectory(at: stage, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? files.removeItem(at: stage) }
        let keys = project.availableLanguages
        guard !keys.isEmpty else { throw CreativeIssue.invalid }
        for (i, key) in keys.enumerated() {
            try Task.checkCancellation()
            var version = project
            version.activateLanguage(key)
            let edit = version.timeline(pauses: pauses)
            let dest = stage.appending(path: key)
            try files.createDirectory(at: dest, withIntermediateDirectories: false)
            let guide = version.guide?.visible(in: edit)
            let parts = guide?.ready == true ? 4.0 : 1.0
            try await Renderer.export(edit, to: dest.appending(path: "Tutorial.mp4"), options: options) {
                progress((Double(i) + $0 / parts) / Double(keys.count))
            }
            if !edit.subtitles.isEmpty {
                try edit.subtitles.write(to: dest.appending(path: "Tutorial.srt"), atomically: true, encoding: .utf8)
            }
            if let guide, guide.ready {
                let formats: [GuideExport.Format] = [.pdf, .markdown, .interactive]
                for (j, format) in formats.enumerated() {
                    try await GuideExport.write(
                        guide, edit: edit, format: format, to: dest.appending(path: "Guide" + format.fileSuffix),
                        terms: terms
                    ) {
                        progress((Double(i) + (Double(j + 1) + $0) / parts) / Double(keys.count))
                    }
                }
            }
        }
        try Task.checkCancellation()
        try files.moveItem(at: stage, to: folder)
        progress(1)
    }
}
