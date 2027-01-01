import AVFoundation
import CoreImage
import ImageIO
import XCTest

@testable import ScreenlyCore

final class RenderExportTests: XCTestCase {
    private let bounds = CGRect(x: 0, y: 0, width: 320, height: 180)

    /// Three solid frames and a synthetic tone. No display, microphone, or external tools.
    func writeSource(to source: URL, using context: CIContext) async throws {
        let writer = try AVAssetWriter(outputURL: source, fileType: .mov)
        let video = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: Int(bounds.width), AVVideoHeightKey: Int(bounds.height),
            ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: video,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: Int(bounds.width),
                kCVPixelBufferHeightKey as String: Int(bounds.height),
                kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
            ])
        writer.add(video)

        let wave = source.deletingPathExtension().appendingPathExtension("wav")
        let samples: [Int16] = (0..<19_200).map { $0 % 64 < 32 ? 6000 : -6000 }
        try AudioTranscriber.waveFile(samples: samples).write(to: wave)
        let signal = AVURLAsset(url: wave)
        let tracks = try await signal.loadTracks(withMediaType: .audio)
        let reader = try AVAssetReader(asset: signal)
        let output = AVAssetReaderTrackOutput(track: try XCTUnwrap(tracks.first), outputSettings: nil)
        reader.add(output)
        let audio = AVAssetWriterInput(
            mediaType: .audio,
            outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVNumberOfChannelsKey: 1, AVSampleRateKey: 16_000,
            ])
        writer.add(audio)
        guard reader.startReading(), writer.startWriting() else {
            throw reader.error ?? writer.error ?? CocoaError(.fileWriteUnknown)
        }
        writer.startSession(atSourceTime: .zero)
        let pool = try XCTUnwrap(adaptor.pixelBufferPool)
        let colors = [CIColor.red, .green, .blue]
        var frameIndex = 0
        var audioDone = false
        let deadline = ContinuousClock.now + .seconds(15)
        // Interleave both inputs. An encoder under load can back-pressure even a three-frame movie.
        while !audioDone || frameIndex < colors.count {
            guard writer.status == .writing, ContinuousClock.now < deadline else {
                writer.cancelWriting()
                throw writer.error ?? CocoaError(.fileWriteUnknown)
            }
            var advanced = false
            if frameIndex < colors.count && video.isReadyForMoreMediaData {
                var buffer: CVPixelBuffer?
                XCTAssertEqual(CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer), kCVReturnSuccess)
                let pixels = try XCTUnwrap(buffer)
                context.render(CIImage(color: colors[frameIndex]).cropped(to: bounds), to: pixels)
                let stamp = CMTime(value: Int64(frameIndex * 2), timescale: 5)
                guard adaptor.append(pixels, withPresentationTime: stamp) else {
                    throw writer.error ?? CocoaError(.fileWriteUnknown)
                }
                frameIndex += 1
                if frameIndex == colors.count { video.markAsFinished() }
                advanced = true
            }
            if !audioDone && audio.isReadyForMoreMediaData {
                if let sample = output.copyNextSampleBuffer() {
                    guard audio.append(sample) else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
                } else {
                    if let error = reader.error { throw error }
                    audio.markAsFinished()
                    audioDone = true
                }
                advanced = true
            }
            if !advanced { try await Task.sleep(for: .milliseconds(3)) }
        }
        writer.endSession(atSourceTime: CMTime(value: 6, timescale: 5))
        await writer.finishWriting()
        if let error = writer.error { throw error }
    }

    func testPrivacyReviewUsesOnlyTheAudibleEditedTime() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = folder.appendingPathComponent("source.mov")
        let file = folder.appendingPathComponent("mix.m4a")
        try await writeSource(to: source, using: CIContext())
        var edit = Edit(source: source, duration: 1.2, cuts: [.init(start: 0.4, end: 0.8)])
        edit.voiceovers = [Voiceover(url: folder.appendingPathComponent("source.wav"), start: 0, end: 1.2)]
        let created = try await PrivacyReview.exportMix(edit, to: file)
        XCTAssertTrue(created)
        let audio = AVURLAsset(url: file)
        let duration = try await audio.load(.duration)
        let video = try await audio.loadTracks(withMediaType: .video)
        XCTAssertTrue(video.isEmpty)
        XCTAssertEqual(duration.seconds, 0.8, accuracy: 0.05)
    }

    func testRoundTripEditedMP4AndGIF() async throws {
        let context = CIContext()
        try XCTSkipIf(
            context.createCGImage(CIImage(color: .red), from: bounds) == nil,
            "This environment cannot render a Core Image frame.")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = folder.appendingPathComponent("source.mov")
        try await writeSource(to: source, using: context)
        let edit = Edit(
            source: source, duration: 1.2,
            clicks: [.init(time: 0.3, x: 0.8, y: 0.2)],
            captions: [.init(start: 0.1, end: 1.2, text: "Screenly")],
            cuts: [.init(start: 0.4, end: 0.8)])
        func checkCenter(_ frame: CGImage, channel: Int) {
            XCTAssertEqual(frame.width, Int(bounds.width))
            XCTAssertEqual(frame.height, Int(bounds.height))
            var pixel = [UInt8](repeating: 0, count: 4)
            context.render(
                CIImage(cgImage: frame), toBitmap: &pixel, rowBytes: 4,
                bounds: CGRect(x: bounds.midX, y: bounds.midY, width: 1, height: 1),
                format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
            XCTAssertGreaterThan(pixel[channel], 200)
            XCTAssertLessThan(pixel[1], 50)
        }
        let video = folder.appendingPathComponent("render.mp4")
        try await Renderer.export(edit, to: video) { _ in }
        let asset = AVURLAsset(url: video)
        let duration = try await asset.load(.duration)
        XCTAssertEqual(duration.seconds, 0.8, accuracy: 0.04)
        let tracks = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertEqual(tracks.count, 1)
        let frames = AVAssetImageGenerator(asset: asset)
        frames.requestedTimeToleranceBefore = .zero
        frames.requestedTimeToleranceAfter = .zero
        checkCenter(try await frames.image(at: CMTime(value: 1, timescale: 5)).image, channel: 0)
        checkCenter(try await frames.image(at: CMTime(value: 3, timescale: 5)).image, channel: 2)

        let gif = folder.appendingPathComponent("render.gif")
        try await Renderer.export(edit, to: gif) { _ in }
        let data = try XCTUnwrap(CGImageSourceCreateWithURL(gif as CFURL, nil))
        XCTAssertEqual(CGImageSourceGetCount(data), 8)
        checkCenter(try XCTUnwrap(CGImageSourceCreateImageAtIndex(data, 2, nil)), channel: 0)
        checkCenter(try XCTUnwrap(CGImageSourceCreateImageAtIndex(data, 6, nil)), channel: 2)
    }
}
