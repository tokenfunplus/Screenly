import AVFoundation
import Foundation

/// A proposal points at original media until a new movie is explicitly created.
public struct ProjectClip: Identifiable, Sendable, Equatable {
    public let id = UUID()
    public let project: Project
    public let range: TimeSpan
    var replaced: [String: [GuideStep]]?
    public var isReplacement: Bool { replaced != nil }

    public init(_ project: Project, range: TimeSpan? = nil) {
        self.project = project
        self.range = range ?? TimeSpan(start: project.start, end: project.end)
    }

    public static func timeline(_ project: Project, bySteps: Bool = false) -> [Self] {
        let splits: [Double]
        if bySteps {
            let times = (project.guide?.visible(in: project.timeline(pauses: [])).steps ?? []).map(\.time).sorted()
            splits = zip(times, times.dropFirst()).map { ($0 + $1) / 2 }
        } else {
            splits = project.splits ?? []
        }
        let points =
            [project.start] + Set(splits.filter { $0 > project.start && $0 < project.end }).sorted() + [project.end]
        return zip(points, points.dropFirst()).map { Self(project, range: .init(start: $0, end: $1)) }
    }

    public func replacing(with movie: Project) -> Self {
        var replacement = Self(movie)
        let versions = project.availableLanguages.map { key in
            let track = project.languageKey == key ? TutorialLanguage(project) : project.languages?[key]
            let steps =
                track?.guide?.visible(in: project.timeline(pauses: [])).steps.filter {
                    range.start <= $0.time && $0.time < range.end
                } ?? []
            return (key, steps)
        }
        replacement.replaced = replaced ?? Dictionary(uniqueKeysWithValues: versions)
        return replacement
    }

    public static func open(_ url: URL) async throws -> Self {
        guard url.isFileURL else { throw CocoaError(.fileReadUnsupportedScheme) }
        let duration = try await CaptureSegments.duration(of: url)
        let file = try Project.file(for: url)
        if FileManager.default.fileExists(atPath: file.path) {
            var project = try Project.load(from: file, movie: url, duration: duration)
            if project.removePauses {
                let analysis = try await AudioAnalysis.analyze(url: url)
                project.lockPauses(analysis.silences)
            }
            return Self(project)
        }
        return Self(Project(edit: Edit(source: url, duration: duration)))
    }

    /// Keep source captures untouched. The new movie and its sidecars become
    /// visible together only when all media and edit transforms have succeeded.
    public static func assemble(_ clips: [Self], using base: Project, in directory: URL) async throws -> Project {
        guard directory.isFileURL, !clips.isEmpty,
            clips.allSatisfy({
                $0.project.edit.source.isFileURL && $0.range.start >= 0 && $0.range.end <= $0.project.edit.duration
                    && $0.range.duration >= 1 / 600.0
            })
        else { throw CreativeIssue.invalid }
        let fm = FileManager.default
        let stage = directory.appending(path: ".assembly-\(UUID().uuidString)", directoryHint: .isDirectory)
        try fm.createDirectory(at: stage, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? fm.removeItem(at: stage) }
        let name = "Sequence \(UUID().uuidString.prefix(8))"
        let output = directory.appending(path: name, directoryHint: .isDirectory)
        let movie = stage.appendingPathComponent(name + ".mov")
        let builder = ClipMedia()
        var placements = [ClipPlacement]()
        for clip in clips {
            try Task.checkCancellation()
            placements.append(try await builder.add(clip))
        }
        let camera = try await builder.finish(movie)
        let duration = try await CaptureSegments.duration(of: movie)
        guard abs(duration - builder.elapsed.seconds) < 0.1 else { throw CreativeIssue.invalid }
        var edit = Edit(
            source: output.appendingPathComponent(movie.lastPathComponent), duration: duration, style: base.edit.style)
        edit.audio = base.edit.audio
        var metadata = CaptureMetadata(
            camera: camera.map { output.appendingPathComponent($0.lastPathComponent) }, fps: builder.fps)
        metadata.independentCursor = clips.contains { $0.project.edit.capture?.independentCursor == true }
        var cuts = [TimeSpan]()
        var splits = Set<Double>()
        for (i, placement) in placements.enumerated() {
            if i > 0 { splits.insert(placement.start) }
            let project = placement.clip.project
            for split in project.splits ?? [] where placement.contains(split) {
                splits.insert(placement.time(split))
            }
            for cut in project.manualRanges {
                if var span = placement.overlap(cut.start, cut.end) {
                    span.end = min(duration, span.end)
                    if span.end > span.start { cuts.append(span) }
                }
            }
            placement.putPicture(into: &edit, metadata: &metadata)
        }
        edit.capture = metadata
        var result = Project(edit: edit)
        result.activeLanguage = base.languageKey
        result.glossary = base.glossary
        result.splits = splits.filter { $0 > 0 && $0 < duration }.sorted()
        result.manualCuts = cuts
        var tracks = [String: TutorialLanguage]()
        let locales = clips.reduce(into: Set(base.availableLanguages)) { keys, clip in
            keys.formUnion(clip.project.availableLanguages.filter { $0 != "original" })
        }
        for locale in locales {
            var baseTrack = TutorialLanguage(result)
            var decisions = [SemanticEdit.Decision]()
            var steps = [GuideStep]()
            var usedIDs = Set<UUID>()
            let template = base.languageKey == locale ? TutorialLanguage(base) : base.languages?[locale]
            var guide = template?.guide
            for p in placements {
                let source = p.clip.project
                let match =
                    locale == source.languageKey || (source.languageKey == "original" && locale == base.languageKey)
                let track = match ? TutorialLanguage(source) : source.languages?[locale]
                let captions = p.captions(track?.captions ?? [])
                for (index, cue) in captions {
                    if let semantic = track?.semantic, let old = semantic.decisions.first(where: { $0.id == index }) {
                        decisions.append(
                            .init(
                                id: baseTrack.captions.count, reason: old.reason, remove: semantic.enabled && old.remove
                            ))
                    }
                    baseTrack.captions.append(cue)
                }
                var speeds = baseTrack.speeds ?? []
                for speed in track?.speeds ?? source.edit.speeds ?? [] {
                    if let span = p.overlap(speed.start, speed.end) {
                        speeds.append(.init(start: span.start, end: span.end, rate: speed.rate))
                    }
                }
                baseTrack.speeds = speeds
                let voices = try await p.voiceovers(track?.voiceovers ?? [], stage: stage, output: output)
                if !voices.isEmpty { baseTrack.voiceovers = (baseTrack.voiceovers ?? []) + voices }
                if guide == nil { guide = track?.guide }
                let mapped = p.steps(track?.guide?.steps ?? [], locale: locale, hasGuide: guide != nil)
                for var step in mapped where step.time < duration {
                    if usedIDs.contains(step.id) {
                        step.id = UUID()
                        step.destination = nil
                        step.branches = nil
                    }
                    usedIDs.insert(step.id)
                    steps.append(step)
                }
            }
            for i in steps.indices {
                if let id = steps[i].destination, !usedIDs.contains(id) { steps[i].destination = nil }
                steps[i].branches?.removeAll { !usedIDs.contains($0.destination) }
            }
            if !steps.isEmpty {
                guide?.steps = steps
                baseTrack.guide = guide
            }
            if !decisions.isEmpty { baseTrack.semantic = SemanticEdit(decisions: decisions) }
            tracks[locale] = baseTrack
        }
        guard let main = tracks.removeValue(forKey: base.languageKey) else { throw CreativeIssue.invalid }
        result.edit.captions = main.captions
        result.edit.voiceovers = main.voiceovers
        result.edit.speeds = main.speeds
        result.guide = main.guide
        result.semantic = main.semantic
        result.languages = tracks.isEmpty ? nil : tracks
        guard result.validLanguages, result.guide?.isValid(duration: duration) ?? true,
            result.speechForEditing.outputDuration > 0
        else { throw CreativeIssue.invalid }
        try Task.checkCancellation()
        try fm.moveItem(at: stage, to: output)
        return result
    }
}

extension Project {
    public mutating func lockPauses(_ silences: [TimeSpan]) {
        guard removePauses else { return }
        var copy = self
        copy.semantic = nil
        manualCuts = copy.timeline(pauses: silences).cuts
        removePauses = false
    }
}

struct ClipPlacement {
    let clip: ProjectClip
    let start: Double
    let rect: CGRect
    func contains(_ seconds: Double) -> Bool { clip.range.start <= seconds && seconds < clip.range.end }
    func time(_ source: Double) -> Double { start + (source - clip.range.start) }
    func overlap(_ a: Double, _ b: Double) -> TimeSpan? {
        let low = max(clip.range.start, a)
        let high = min(clip.range.end, b)
        guard high > low else { return nil }
        return TimeSpan(start: time(low), end: time(high))
    }

    func point(_ pt: CGPoint) -> CGPoint {
        CGPoint(x: rect.minX + pt.x * rect.width, y: rect.minY + pt.y * rect.height)
    }
    func frame(_ box: CGRect) -> CGRect {
        CGRect(origin: point(box.origin), size: .init(width: box.width * rect.width, height: box.height * rect.height))
    }
    func pointer(_ input: [PointerSample]) -> [PointerSample] {
        input.compactMap { p -> PointerSample? in
            guard contains(p.time) else { return nil }
            if p.x < 0 || p.y < 0 { return PointerSample(time: time(p.time), x: -1, y: -1) }
            let pt = point(CGPoint(x: p.x, y: p.y))
            return PointerSample(time: time(p.time), x: pt.x, y: pt.y)
        }
    }

    func captions(_ input: [Caption]) -> [(Int, Caption)] {
        input.enumerated().compactMap { (i, caption) in
            guard let span = overlap(caption.start, caption.end) else { return nil }
            if contains(caption.start), caption.end <= clip.range.end {
                var result = caption
                result.retime(to: span)
                return (i, result)
            }
            let words = caption.timedWords.compactMap { word -> TimedWord? in
                guard contains((word.start + word.end) / 2), let kept = overlap(word.start, word.end) else {
                    return nil
                }
                return .init(start: kept.start, end: kept.end, text: word.text)
            }
            return words.isEmpty
                ? nil : (i, Caption(start: span.start, end: span.end, text: TimedWord.joined(words), words: words))
        }
    }

    func putPicture(into edit: inout Edit, metadata: inout CaptureMetadata) {
        let source = clip.project.edit
        edit.clicks += pointer(source.clicks)
        if metadata.independentCursor != true || source.capture?.independentCursor == true {
            edit.motion += pointer(source.motion)
        }
        if metadata.independentCursor == true {
            edit.motion.append(PointerSample(time: time(clip.range.end), x: -1, y: -1))
        }
        for var frame in source.keyframes ?? [] where contains(frame.time) {
            let pt = point(CGPoint(x: frame.x, y: frame.y))
            frame.time = time(frame.time)
            frame.x = pt.x
            frame.y = pt.y
            if edit.keyframes == nil { edit.keyframes = [] }
            edit.keyframes?.append(frame)
        }
        for var mask in source.masks ?? [] {
            guard let span = overlap(mask.start, mask.end) else { continue }
            mask.start = span.start
            mask.end = span.end
            let box = frame(mask.box)
            mask.x = box.minX
            mask.y = box.minY
            mask.width = box.width
            mask.height = box.height
            if let path = mask.path {
                // Retain surrounding samples to preserve swept regions at both cut edges.
                let lo = max(0, path.lowerIndex { $0.time >= clip.range.start } - 1)
                let hi = min(path.count, path.lowerIndex { $0.time >= clip.range.end } + 1)
                mask.path = path[lo..<hi].map { .init(time: time($0.time), rect: frame($0.rect)) }
            }
            if edit.masks == nil { edit.masks = [] }
            edit.masks?.append(mask)
        }
        guard let capture = source.capture else { return }
        metadata.markers += capture.markers.filter(contains).map(time)
        let focus = pointer(capture.focus ?? [])
        if !focus.isEmpty { metadata.focus = (metadata.focus ?? []) + focus }
        for var interaction in capture.interactions ?? [] where contains(interaction.time) {
            let pt = point(.init(x: interaction.x, y: interaction.y))
            interaction.time = time(interaction.time)
            interaction.x = pt.x
            interaction.y = pt.y
            if metadata.interactions == nil { metadata.interactions = [] }
            metadata.interactions?.append(interaction)
        }
        metadata.shortcuts += captions(capture.shortcuts).map { $0.1 }
        for var mark in capture.drawings {
            guard let span = overlap(mark.start, mark.end) else { continue }
            mark.start = span.start
            mark.end = span.end
            mark.points = mark.points.map(point)
            metadata.drawings.append(mark)
        }
    }

    func steps(_ items: [GuideStep], locale: String, hasGuide: Bool) -> [GuideStep] {
        if let previous = clip.replaced?[locale], !previous.isEmpty {
            let kept = clip.project.timeline(pauses: [])
            let lower = kept.outputTime(at: clip.range.start)
            let length = kept.outputTime(at: clip.range.end) - lower
            guard length > 0 else { return [] }
            return previous.enumerated().map { index, item in
                var step = item
                let fraction = (Double(index) + 0.5) / Double(previous.count)
                step.time = time(kept.sourceTime(at: lower + fraction * length))
                step.point = nil
                step.branches = nil
                step.needsReview = true
                return step
            }
        }
        var steps = items.filter { contains($0.time) }
        for i in steps.indices {
            steps[i].time = time(steps[i].time)
            steps[i].point = steps[i].point.map(point)
            steps[i].branches = steps[i].branches?.map { link in
                var copy = link
                copy.point = point(link.point)
                return copy
            }
        }
        if steps.isEmpty && hasGuide && items.isEmpty {
            let kept = clip.project.timeline(pauses: [])
            let a = kept.outputTime(at: clip.range.start)
            let b = kept.outputTime(at: clip.range.end)
            if b > a {
                var review = GuideStep(
                    time: time(kept.sourceTime(at: (a + b) / 2)), text: L("Review the highlighted moment."))
                review.needsReview = true
                steps.append(review)
            }
        }
        return steps
    }

    /// A split through a narration clip must not repeat the entire spoken
    /// line on both sides. Only crossing clips require new audio files.
    func voiceovers(_ voices: [Voiceover], stage: URL, output: URL) async throws -> [Voiceover] {
        var result = [Voiceover]()
        for voice in voices {
            guard let span = overlap(voice.start, voice.end) else { continue }
            var url = voice.url
            if voice.start < clip.range.start || voice.end > clip.range.end {
                guard url.isFileURL else { throw RenderError.voice }
                let asset = AVURLAsset(url: url)
                guard let track = try await asset.loadTracks(withMediaType: .audio).first,
                    let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A)
                else { throw RenderError.voice }
                let full = try await track.load(.timeRange)
                let rate = full.duration.seconds / (voice.end - voice.start)
                let low = full.start + Renderer.mediaTime(max(0, clip.range.start - voice.start) * rate)
                let high = min(full.end, full.start + Renderer.mediaTime((clip.range.end - voice.start) * rate))
                session.timeRange = CMTimeRange(start: low, end: high)
                let name = UUID().uuidString + ".m4a"
                try await session.export(to: stage.appendingPathComponent(name), as: .m4a)
                url = output.appendingPathComponent(name)
            }
            result.append(Voiceover(url: url, start: span.start, end: span.end))
        }
        return result
    }
}
