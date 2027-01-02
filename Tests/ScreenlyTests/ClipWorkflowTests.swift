import AVFoundation
import CoreImage
import XCTest

@testable import ScreenlyCore

final class ClipWorkflowTests: XCTestCase {
    func testClipPlacementRemapsVisibleContentAndPrivacy() throws {
        var source = Edit(
            source: URL(fileURLWithPath: "/example.mov"), duration: 8,
            clicks: [.init(time: 1, x: 0.5, y: 0.5), .init(time: 4, x: 1, y: 0)])
        source.masks = [PrivacyMask(start: 2, end: 7, x: 0.1, y: 0.2, width: 0.4, height: 0.4)]
        source.capture = .init(markers: [2, 4, 6])
        let clip = ProjectClip(Project(edit: source), range: .init(start: 3, end: 6))
        let placement = ClipPlacement(clip: clip, start: 2, rect: CGRect(x: 0.25, y: 0, width: 0.5, height: 1))
        var output = Edit(source: URL(fileURLWithPath: "/joined.mov"), duration: 5)
        var metadata = CaptureMetadata()
        placement.putPicture(into: &output, metadata: &metadata)
        XCTAssertEqual(output.clicks, [.init(time: 3, x: 0.75, y: 0)])
        XCTAssertEqual(metadata.markers, [3])
        let mask = try XCTUnwrap(output.masks?.first)
        XCTAssertEqual(mask.start, 2)
        XCTAssertEqual(mask.end, 5)
        XCTAssertEqual(mask.x, 0.30, accuracy: 0.001)
        XCTAssertEqual(mask.width, 0.2, accuracy: 0.001)
    }

    func testStepReplacementRetainsInstructionAndFlagsReviewAcrossLanguages() throws {
        var project = Project(edit: Edit(source: URL(fileURLWithPath: "/demo.mov"), duration: 10))
        project.guide = StepGuide(
            title: "Demo", steps: [GuideStep(time: 2, text: "One"), GuideStep(time: 6, point: .zero, text: "Two")])
        project.languages = ["ja": TutorialLanguage(project)]
        let clips = ProjectClip.timeline(project, bySteps: true)
        XCTAssertEqual(clips.map(\.range), [.init(start: 0, end: 4), .init(start: 4, end: 10)])
        let replacement = clips[1].replacing(
            with: Project(edit: Edit(source: URL(fileURLWithPath: "/take.mov"), duration: 3)))
        let placement = ClipPlacement(clip: replacement, start: 4, rect: .init(x: 0, y: 0, width: 1, height: 1))
        for code in project.availableLanguages {
            let step = try XCTUnwrap(placement.steps([], locale: code, hasGuide: true).first)
            XCTAssertEqual(step.id, project.guide?.steps.last?.id)
            XCTAssertEqual(step.text, "Two")
            XCTAssertEqual(step.time, 5.5)
            XCTAssertNil(step.point)
            XCTAssertEqual(step.needsReview, true)
        }
    }
}

extension RenderExportTests {
    func testClipSequenceWritesNewSourceAndReordersFrames() async throws {
        let context = CIContext()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = folder.appendingPathComponent("source.mov")
        try await writeSource(to: source, using: context)
        let original = try Data(contentsOf: source)
        let duration = try await CaptureSegments.duration(of: source)
        var project = Project(
            edit: Edit(
                source: source, duration: duration,
                captions: [Caption(start: 0, end: 0.3, text: "First"), Caption(start: 0.85, end: 1.1, text: "Last")]))
        project.splits = [0.8]
        project.guide = StepGuide(
            title: "Steps", steps: [.init(time: 0.1, text: "First"), .init(time: 1, text: "Last")])
        project.edit.voiceovers = [.init(url: folder.appendingPathComponent("source.wav"), start: 0, end: 1.2)]
        project.languages = ["ja": TutorialLanguage(project)]
        let clips = ProjectClip.timeline(project)
        let assembled = try await ProjectClip.assemble(Array(clips.reversed()), using: project, in: folder)
        XCTAssertNotEqual(assembled.edit.source, source)
        XCTAssertEqual(try Data(contentsOf: source), original)
        XCTAssertEqual(assembled.edit.captions.map(\.text), ["Last", "First"])
        XCTAssertEqual(assembled.languages?["ja"]?.guide?.steps.map(\.text), ["Last", "First"])
        XCTAssertEqual(assembled.edit.duration, duration, accuracy: 0.05)
        XCTAssertEqual(assembled.edit.voiceovers?.count, 2)
        let asset = AVURLAsset(url: assembled.edit.source)
        let tracks = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertEqual(tracks.count, 1)
        let first = try await FrameReview(url: assembled.edit.source).frame(0.18)
        let last = try await FrameReview(url: assembled.edit.source).frame(0.56)
        for (picture, channel) in [(first, 2), (last, 0)] {
            var pixel = [UInt8](repeating: 0, count: 4)
            context.render(
                CIImage(cgImage: picture), toBitmap: &pixel, rowBytes: 4,
                bounds: CGRect(x: 160, y: 90, width: 1, height: 1), format: .RGBA8,
                colorSpace: CGColorSpaceCreateDeviceRGB())
            XCTAssertGreaterThan(pixel[channel], 190)
        }
        try await Renderer.export(assembled.timeline(pauses: []), to: folder.appendingPathComponent("output.mp4")) {
            _ in
        }
    }

    func testPortableArchiveMovesMediaAndRejectsExternalPaths() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = folder.appendingPathComponent("demo.mov")
        try await writeSource(to: source, using: CIContext())
        let audio = source.deletingPathExtension().appendingPathExtension("wav")
        let duration = try await CaptureSegments.duration(of: source)
        var project = Project(edit: Edit(source: source, duration: duration))
        project.edit.voiceovers = [.init(url: audio, start: 0, end: 0.4)]
        project.languages = ["ja": TutorialLanguage(project)]
        project.edit.voiceovers = nil
        let archive = folder.appendingPathComponent("Example.screenly")
        try await ProjectArchive.write(project, to: archive)
        let manifest = archive.appendingPathComponent("Project.json")
        let text = try String(contentsOf: manifest, encoding: .utf8)
        XCTAssertFalse(text.contains(folder.lastPathComponent))
        let restored = try await ProjectArchive.restore(from: archive, into: folder)
        XCTAssertNotEqual(restored.edit.source, source)
        XCTAssertEqual(try Data(contentsOf: restored.edit.source), try Data(contentsOf: source))
        let voice = try XCTUnwrap(restored.languages?["ja"]?.voiceovers?.first?.url)
        XCTAssertNotEqual(voice, audio)
        XCTAssertEqual(try Data(contentsOf: voice), try Data(contentsOf: audio))
        try project.save(to: manifest)
        do {
            _ = try await ProjectArchive.restore(from: archive, into: folder)
            XCTFail("Archive restoration must require bundled assets")
        } catch let error as CocoaError { XCTAssertEqual(error.code, .fileReadCorruptFile) }
    }

    func testRecoveryFindsJournalAndPreservesOriginalTakes() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let takes = folder.appendingPathComponent("Interrupted.takes")
        try FileManager.default.createDirectory(at: takes, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = takes.appendingPathComponent(UUID().uuidString + ".mp4")
        try await writeSource(to: source, using: CIContext())
        let duration = try await CaptureSegments.duration(of: source)
        let segment = CaptureSegment(movie: source, devices: nil, offset: 0, duration: duration, clicks: [], motion: [])
        try TakeJournal.write([segment], metadata: .init(markers: [0.55]), retakes: [], in: takes)
        let candidates = try await RecoverableRecording.discover(in: folder)
        let project = try await XCTUnwrap(candidates.first).recover(into: folder)
        XCTAssertEqual(candidates.count, 1)
        XCTAssertEqual(project.edit.capture?.markers, [0.55])
        XCTAssertNotEqual(project.edit.source, source)
        XCTAssertEqual(try Data(contentsOf: project.edit.source), try Data(contentsOf: source))
        TakeJournal.clear(in: takes)
        let orphaned = try await RecoverableRecording.discover(in: folder)
        XCTAssertEqual(orphaned.first?.id.lastPathComponent, source.lastPathComponent)
    }
}
