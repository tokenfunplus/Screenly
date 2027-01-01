import AVFoundation
import CoreImage
import XCTest

@testable import Screenly
@testable import ScreenlyCore

final class RenderFeatureTests: XCTestCase {
    let url = URL(fileURLWithPath: "/example.mov")

    func testSpeedMappingAcrossSpliceAndImportedKeyframe() {
        var edit = Edit(
            source: url, duration: 12, captions: [.init(start: 6, end: 7, text: "Words")],
            cuts: [.init(start: 4, end: 6)])
        edit.speeds = [.init(start: 2, end: 8, rate: 2), .init(start: 9, end: 10, rate: 0.5)]
        edit.keyframes = [.init(time: 6, x: 0.25, y: 0.8, zoom: 2)]
        XCTAssertEqual(edit.outputDuration, 9, accuracy: 0.0001)
        XCTAssertEqual(edit.outputTime(at: 6), 3, accuracy: 0.0001)
        XCTAssertEqual(edit.sourceTime(at: 3), 6, accuracy: 0.0001)
        XCTAssertEqual(edit.sourceTime(at: 3.25), 6.5, accuracy: 0.0001)
        XCTAssertEqual(edit.outputTime(at: 5), 3, accuracy: 0.0001)
        XCTAssertEqual(edit.outputTime(at: 9.5), 6, accuracy: 0.0001)
        XCTAssertEqual(edit.sourceTime(at: 6), 9.5, accuracy: 0.0001)
        XCTAssertTrue(edit.subtitles.contains("00:00:03,000 --> 00:00:03,500"))
        let peak = RenderScene(edit).camera(at: 3)
        XCTAssertEqual(peak.zoom, 2)
        XCTAssertEqual(peak.focus.x, 0.25, accuracy: 0.0001)
        XCTAssertEqual(peak.focus.y, 0.2, accuracy: 0.0001)
    }

    func testTwoHourClockAndVersionIndependence() throws {
        var cuts: [TimeSpan] = []
        for i in 0..<1800 {
            let base = Double(i) * 4
            cuts.append(TimeSpan(start: base + 1, end: base + 2))
        }
        var edit = Edit(source: url, duration: 7200, cuts: cuts)
        XCTAssertEqual(edit.outputDuration, 5400)
        let original = edit
        edit.speeds = [.init(start: 0, end: 7200, rate: 2)]
        XCTAssertEqual(edit.outputDuration, 2700)
        for i in 0..<1800 {
            let second = Double(i * 4)
            XCTAssertEqual(edit.outputTime(at: second), Double(i) * 1.5)
            XCTAssertEqual(edit.sourceTime(at: Double(i) * 1.5), second)
        }
        edit.cuts.removeAll()
        XCTAssertEqual(edit.outputDuration, 3600)
        edit.duration = 1200
        XCTAssertEqual(edit.outputDuration, 600)
        XCTAssertEqual(original.outputDuration, 5400)
        let snapshot = try JSONEncoder().encode(edit)
        let decoded = try JSONDecoder().decode(Edit.self, from: snapshot)
        XCTAssertEqual(decoded, edit)
        XCTAssertEqual(decoded.outputDuration, 600)
        XCTAssertFalse(String(decoding: snapshot, as: UTF8.self).contains("clock"))
    }

    func testProfilesAndDimensions() {
        let profile = DeliveryOptions(longEdge: 1920)
        let wide = CGSize(width: 3840, height: 2160)
        XCTAssertEqual(profile.renderSize(original: wide, aspect: .portrait), CGSize(width: 1080, height: 1920))
        XCTAssertEqual(profile.renderSize(original: wide, aspect: .classic), CGSize(width: 1920, height: 1440))
        XCTAssertEqual(profile.renderSize(original: wide, aspect: .square), CGSize(width: 1920, height: 1920))
        XCTAssertEqual(
            profile.renderSize(original: .init(width: 100, height: 50), aspect: .source), CGSize(width: 100, height: 50)
        )
    }

    func testMaskAndPictureInPictureAfterCut() throws {
        var edit = Edit(source: url, duration: 3, cuts: [TimeSpan(start: 0, end: 1)])
        edit.masks = [PrivacyMask(start: 1.25, end: 1.8, x: 0.32, y: 0.32, width: 0.36, height: 0.36)]
        edit.style.backdrop = .none
        let frame = CGRect(x: 0, y: 0, width: 640, height: 360)
        let red = CIImage(color: .red).cropped(to: frame)
        let green = CIImage(color: .green).cropped(to: frame)
        let context = CIContext()
        try XCTSkipIf(context.createCGImage(red, from: frame) == nil, "Core Image is unavailable.")
        func pixel(_ x: Double, _ y: Double, _ second: Double) -> [UInt8] {
            let result = RenderScene(edit).frame(red, size: frame.size, time: second, cameraImage: green)
            var bytes = [UInt8](repeating: 0, count: 4)
            context.render(
                result, toBitmap: &bytes, rowBytes: 4, bounds: CGRect(x: x, y: y, width: 1, height: 1),
                format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
            return bytes
        }
        XCTAssertEqual(pixel(320, 180, 0.4), [0, 0, 0, 255])
        XCTAssertEqual(pixel(320, 180, 0.9)[0], 255)
        XCTAssertEqual(pixel(570, 70, 0.4)[1], 255)
        edit.style.showCamera = false
        XCTAssertEqual(pixel(570, 70, 0.4)[0], 255)
    }

    func testQueuedExportDoesNotReplaceSubsequentChanges() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let output = folder.appending(path: "captions.srt")
        try Data("First".utf8).write(to: output)
        let delivery = RenderDelivery(edit: Edit(source: url, duration: 4), ext: "srt", url: output, options: .init())
        try Data("New content".utf8).write(to: output)
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 5000)], ofItemAtPath: output.path)
        do {
            try await delivery.write { _ in }
            XCTFail("The output changed while waiting.")
        } catch {
            XCTAssertEqual((error as? CocoaError)?.code, .fileWriteFileExists)
        }
        XCTAssertEqual(try String(contentsOf: output, encoding: .utf8), "New content")
    }

    func testAudioPaddingExtendsOnlyTheFinalVisibleFrameRange() throws {
        var edit = Edit(source: url, duration: 6.335, cuts: [.init(start: 1, end: 2)])
        let plain = try XCTUnwrap(edit.playbackRanges.last)
        let padding = try XCTUnwrap(Renderer.videoTail(last: plain, videoEnd: 6.32))
        XCTAssertEqual(padding.range.end.seconds, 5.32, accuracy: 0.0001)
        XCTAssertEqual((padding.range.start + padding.length).seconds, 5.335, accuracy: 0.0001)
        XCTAssertNil(Renderer.videoTail(last: plain, videoEnd: 6.335))
        XCTAssertNil(Renderer.videoTail(last: plain, videoEnd: 2))
        edit.speeds = [SpeedRange(start: 6.3, end: 6.335, rate: 2)]
        let fast = try XCTUnwrap(edit.playbackRanges.last)
        let adjusted = try XCTUnwrap(Renderer.videoTail(last: fast, videoEnd: 6.32))
        XCTAssertEqual(adjusted.range.start.seconds, fast.outputStart, accuracy: 0.0001)
        XCTAssertEqual((adjusted.range.start + adjusted.length).seconds, edit.outputDuration, accuracy: 0.0001)
    }

    func testProtectAllQueuedSources() {
        let a = RenderDelivery(
            edit: Edit(source: url, duration: 4), ext: "mp4", url: url.appendingPathExtension("mp4"), options: .init())
        let b = RenderDelivery(
            edit: Edit(source: a.url, duration: 4), ext: "gif", url: url.appendingPathExtension("gif"), options: .init()
        )
        XCTAssertTrue(RenderDelivery.valid([a]))
        XCTAssertFalse(RenderDelivery.valid([a, b]))
        XCTAssertFalse(RenderDelivery.valid([a, a]))
    }

    func testDecodePriorStyle() throws {
        let data = Data(
            #"{"backdrop":"iris","inset":0.1,"zoom":1.3,"showClicks":true,"showHalo":true,"showCaptions":true}"#.utf8)
        let style = try JSONDecoder().decode(VideoStyle.self, from: data)
        XCTAssertNil(style.aspect)
        XCTAssertNil(style.cameraEffect)
    }
}

extension RenderExportTests {
    @MainActor
    func testCustomEncodingCameraVoiceAndRetimedPortrait() async throws {
        let context = CIContext()
        let frame = CGRect(x: 0, y: 0, width: 320, height: 180)
        try XCTSkipIf(context.createCGImage(CIImage(color: .red), from: frame) == nil, "Core Image is unavailable.")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = folder.appendingPathComponent("demo.mov")
        let camera = folder.appendingPathComponent("camera.mov")
        try await writeSource(to: source, using: context)
        try FileManager.default.copyItem(at: source, to: camera)
        var edit = Edit(source: source, duration: 1.2, cuts: [TimeSpan(start: 0.4, end: 0.8)])
        edit.capture = CaptureMetadata(camera: camera)
        edit.speeds = [.init(start: 0, end: 0.4, rate: 2)]
        edit.voiceovers = [Voiceover(url: folder.appendingPathComponent("demo.wav"), start: 0, end: 1.2)]
        var sound = SoundSettings()
        sound.denoise = true
        sound.levelSpeech = true
        sound.reduceEcho = true
        edit.audio = sound
        edit.style.aspect = .portrait
        let output = folder.appendingPathComponent("portrait.mp4")
        try await Renderer.export(edit, to: output, options: DeliveryOptions(frameRate: 30, megabits: 2)) { _ in }
        let asset = AVURLAsset(url: output)
        let duration = try await asset.load(.duration)
        XCTAssertEqual(duration.seconds, 0.6, accuracy: 0.06)
        let tracks = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertEqual(tracks.count, 1)
        let audio = try await AudioAnalysis.analyze(url: output)
        XCTAssertGreaterThan(audio.waveform.max() ?? 0, 0)
        let image = try await AVAssetImageGenerator(asset: asset).image(at: CMTime(value: 1, timescale: 10)).image
        XCTAssertEqual(image.width, 180)
        XCTAssertEqual(image.height, 320)
        let preview = try await Renderer.playerItem(for: edit)
        edit.style.aspect = .square
        try await Renderer.updateVideo(preview, edit: edit)
        XCTAssertEqual(preview.videoComposition?.renderSize, CGSize(width: 320, height: 320))
    }
}
