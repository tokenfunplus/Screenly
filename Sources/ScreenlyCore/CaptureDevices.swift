@preconcurrency import AVFoundation
import Foundation

/// Record narration independently from ScreenCaptureKit's system mix. The camera and mic
/// share one session clock, so we only have to align that clock with the screen once per take.
@MainActor
final class CaptureDevices: NSObject, AVCaptureFileOutputRecordingDelegate {
    private let capture = AVCaptureSession()
    private let sink = AVCaptureMovieFileOutput()
    private var epoch: Double?
    private var completion: Result<Void, Error>?
    private var stopping = false
    var onEnd: ((String) -> Void)?

    static func authorize(camera: Bool, microphone: Bool) async throws {
        if camera {
            guard await AVCaptureDevice.requestAccess(for: .video) else { throw CaptureIssue.camera }
        }
        if microphone {
            guard await AVCaptureDevice.requestAccess(for: .audio) else { throw CaptureIssue.microphone }
        }
    }

    func prepare(camera: Bool, microphone: Bool, cameraID: String? = nil, microphoneID: String? = nil) async throws {
        for type: AVMediaType in [AVMediaType.video, .audio] {
            if type == .video ? !camera : !microphone { continue }
            let requested = type == .video ? cameraID : microphoneID
            let device = requested.map { AVCaptureDevice(uniqueID: $0) } ?? AVCaptureDevice.default(for: type)
            guard let source = device, source.isConnected, source.hasMediaType(type) else { throw CaptureIssue.device }
            let input = try AVCaptureDeviceInput(device: source)
            guard capture.canAddInput(input) else { throw CaptureIssue.device }
            capture.addInput(input)
        }
        if camera, capture.canSetSessionPreset(.hd1280x720) {
            capture.sessionPreset = .hd1280x720
        }
        guard capture.canAddOutput(sink) else { throw CaptureIssue.device }
        capture.addOutput(sink)
        if camera {
            guard let video = sink.connection(with: .video) else { throw CaptureIssue.device }
            sink.setOutputSettings([AVVideoCodecKey: AVVideoCodecType.h264], for: video)
        }
        if microphone {
            guard let mic = sink.connection(with: .audio) else { throw CaptureIssue.device }
            sink.setOutputSettings(
                [
                    AVFormatIDKey: kAudioFormatMPEG4AAC, AVNumberOfChannelsKey: 1,
                    AVSampleRateKey: 48_000, AVEncoderBitRateKey: 128_000,
                ], for: mic)
        }
        // These are blocking calls. Do not hold the AppKit event loop during hardware startup.
        await Task.detached { [capture] in capture.startRunning() }.value
        guard capture.isRunning else { throw CaptureIssue.device }
    }

    var volume: Double {
        let power = sink.connection(with: .audio)?.audioChannels.map(\.averagePowerLevel).max() ?? -160
        guard power.isFinite else { return 0 }
        return min(1, max(0, (Double(power) + 54) / 54))
    }

    func start(to file: URL) async throws -> Double {
        sink.startRecording(to: file, recordingDelegate: self)
        let deadline = ContinuousClock.now + .seconds(10)
        while epoch == nil, completion == nil, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        if let completion {
            try completion.get()
            throw CaptureIssue.ended
        }
        guard let epoch else { throw CaptureIssue.timeout }
        return epoch
    }

    func stop() async throws {
        guard !stopping else { return }
        stopping = true
        if sink.isRecording { sink.stopRecording() }
        let deadline = ContinuousClock.now + .seconds(15)
        while epoch != nil, completion == nil, ContinuousClock.now < deadline {
            if Task.isCancelled { break }
            try? await Task.sleep(for: .milliseconds(20))
        }
        await Task.detached { [capture] in capture.stopRunning() }.value
        if let completion { try completion.get() } else if epoch != nil { throw CaptureIssue.timeout }
    }

    nonisolated func fileOutput(
        _ output: AVCaptureFileOutput, didStartRecordingTo fileURL: URL, from connections: [AVCaptureConnection]
    ) {
        let duration = output.recordedDuration.seconds
        let start = ProcessInfo.processInfo.systemUptime - (duration.isFinite ? max(0, duration) : 0)
        Task { @MainActor in self.epoch = start }
    }

    nonisolated func fileOutput(
        _ output: AVCaptureFileOutput, didFinishRecordingTo fileURL: URL, from connections: [AVCaptureConnection],
        error: Error?
    ) {
        Task { @MainActor in
            if let error, (error as NSError).userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool != true {
                self.completion = .failure(error)
            } else {
                self.completion = .success(())
            }
            if !self.stopping { self.onEnd?(error?.localizedDescription ?? CaptureIssue.ended.localizedDescription) }
        }
    }
}
