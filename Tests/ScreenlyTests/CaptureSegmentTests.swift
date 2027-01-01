import AVFoundation
import CoreImage
import XCTest

@testable import ScreenlyCore

final class CaptureSequenceTests: XCTestCase {
    private func timestamp(_ seconds: Double) -> CMTime {
        CMTime(seconds: seconds, preferredTimescale: 60_000)
    }

    func testAlignsLateCameraAndTrimsEarlyMicrophone() throws {
        let range = CMTimeRange(start: .zero, duration: timestamp(2))
        let late = try CaptureSegments.alignment(range: range, offset: 0.35, length: timestamp(1))
        XCTAssertEqual(late.at.seconds, 0.35, accuracy: 0.001)
        XCTAssertEqual(late.range.start.seconds, 0, accuracy: 0.001)
        XCTAssertEqual(late.range.duration.seconds, 0.65, accuracy: 0.001)
        let early = try CaptureSegments.alignment(range: range, offset: -0.15, length: timestamp(1))
        XCTAssertEqual(early.at.seconds, 0, accuracy: 0.001)
        XCTAssertEqual(early.range.start.seconds, 0.15, accuracy: 0.001)
        XCTAssertEqual(early.range.duration.seconds, 1, accuracy: 0.001)
        XCTAssertThrowsError(try CaptureSegments.alignment(range: range, offset: 3, length: timestamp(1)))
    }

    func testResolutionDoesNotUpscaleOrDistortPortraitMovies() {
        XCTAssertEqual(
            RecordingResolution.fullHD.size(for: CGSize(width: 2160, height: 3840)),
            CGSize(width: 1080, height: 1920))
        XCTAssertEqual(
            RecordingResolution.retina.size(for: CGSize(width: 800, height: 500)),
            CGSize(width: 800, height: 500))
        XCTAssertEqual(
            RecordingResolution.hd.size(for: CGSize(width: 3840, height: 2160)),
            CGSize(width: 1280, height: 720))
    }

    func testShortcutAllowListExcludesOrdinaryTypingAndUnknownChords() {
        XCTAssertNil(ShortcutLabel.display(code: 40, flags: []))
        XCTAssertNil(ShortcutLabel.display(code: 40, flags: .shift))
        XCTAssertNil(ShortcutLabel.display(code: 40, flags: .option))
        XCTAssertNil(ShortcutLabel.display(code: 123, flags: .command))
        XCTAssertEqual(ShortcutLabel.display(code: 40, flags: .command), "⌘K")
        XCTAssertEqual(ShortcutLabel.display(code: 6, flags: [.command, .shift]), "⇧⌘Z")
    }

    func testSourceAnnotationsSurviveProjectRoundTrip() throws {
        let movie = URL(fileURLWithPath: "/fixture.mp4")
        var edit = Edit(source: movie, duration: 6)
        let drawing = CaptureDrawing(kind: .pen, points: [.zero, CGPoint(x: 1, y: 1)], start: 1, end: 3)
        edit.capture = CaptureMetadata(
            camera: movie.deletingPathExtension().appendingPathExtension("camera.mov"),
            markers: [2, 4], shortcuts: [Caption(start: 3, end: 4, text: "⌘S")], drawings: [drawing], fps: 60)
        var project = Project(edit: edit)
        XCTAssertTrue(project.removeRange(TimeSpan(start: 0, end: 2)))
        let stored = try JSONEncoder().encode(project)
        var loaded = try JSONDecoder().decode(Project.self, from: stored)
        XCTAssertEqual(loaded, project)
        XCTAssertEqual(loaded.timeline(pauses: []).capture?.markers, [2, 4])
        XCTAssertEqual(loaded.timeline(pauses: []).outputTime(at: 4), 2, accuracy: 0.001)
        XCTAssertFalse(loaded.removeRange(TimeSpan(start: 0, end: 6)))
    }
}

extension RenderExportTests {
    /// Simulate two takes separated by an indefinite pause. The source fixture has one video
    /// and one audio stream, allowing it to stand in for both device and screen tracks.
    func testPausedTakesKeepTwoAudioTracksAndSidecarAligned() async throws {
        let context = CIContext()
        let bounds = CGRect(x: 0, y: 0, width: 160, height: 90)
        try XCTSkipIf(
            context.createCGImage(CIImage(color: .red), from: bounds) == nil,
            "This environment cannot render a Core Image frame.")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = folder.appendingPathComponent("capture.mov")
        try await writeSource(to: source, using: context)
        let duration = try await CaptureSegments.duration(of: source)
        let segments = [0.1, -0.05].map {
            CaptureSegment(movie: source, devices: source, offset: $0, duration: duration, clicks: [], motion: [])
        }
        let url = folder.appendingPathComponent("joined.mp4")
        let sidecar = try await CaptureSegments.join(segments, microphone: true, camera: true, to: url)
        let camera = AVURLAsset(url: try XCTUnwrap(sidecar))
        let screen = AVURLAsset(url: url)
        let result = try await screen.load(.duration).seconds
        XCTAssertEqual(result, 2 * duration, accuracy: 0.07)
        let voice = try await screen.loadTracks(withMediaType: .audio)
        XCTAssertEqual(voice.count, 2)
        let video = try await camera.loadTracks(withMediaType: .video)
        XCTAssertEqual(video.count, 1)
        let microphone = try await camera.loadTracks(withMediaType: .audio)
        XCTAssertTrue(microphone.isEmpty)
        let cameraEnd = try await camera.load(.duration).seconds
        XCTAssertEqual(cameraEnd, 2 * duration - 0.05, accuracy: 0.09)
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
        do {
            _ = try await CaptureSegments.join(segments, microphone: true, camera: true, to: url)
            XCTFail("Never replace an existing recording.")
        } catch CaptureIssue.occupied {}
    }
}
