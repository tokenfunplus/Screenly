@preconcurrency import AVFoundation
import AppKit
import Foundation

public struct RecordingInput: Identifiable, Sendable {
    public let id: String
    public let name: String
}

@MainActor
public enum CaptureCheck {
    public static func inputs(camera: Bool) -> [RecordingInput] {
        let type: AVMediaType = camera ? .video : .audio
        let types: [AVCaptureDevice.DeviceType] =
            camera
            ? [.builtInWideAngleCamera, .external, .continuityCamera] : [.microphone, .external]
        return AVCaptureDevice.DiscoverySession(deviceTypes: types, mediaType: type, position: .unspecified).devices
            .filter { $0.isConnected && $0.hasMediaType(type) }
            .map { RecordingInput(id: $0.uniqueID, name: $0.localizedName) }
    }

    public static func denied(camera: Bool) -> Bool {
        let status = AVCaptureDevice.authorizationStatus(for: camera ? .video : .audio)
        return status == .denied || status == .restricted
    }

    public static func freeSpace() -> Int64? {
        guard let folder = FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask).first else {
            return nil
        }
        return try? folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            .volumeAvailableCapacityForImportantUsage
    }

    /// Use the same selected device and encoding as a real take. No system audio or camera.
    public static func testMicrophone(id: String?, progress: (Double, Double) -> Void, playback: () -> Void)
        async throws
    {
        try await CaptureDevices.authorize(camera: false, microphone: true)
        try Task.checkCancellation()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("Test.mov")
        let devices = CaptureDevices()
        do {
            try await devices.prepare(camera: false, microphone: true, microphoneID: id)
            try Task.checkCancellation()
            _ = try await devices.start(to: url)
            for tick in 0..<30 {
                progress(Double(tick) / 30, devices.volume)
                try await Task.sleep(for: .milliseconds(100))
            }
            try await devices.stop()
        } catch {
            try? await devices.stop()
            throw error
        }
        try Task.checkCancellation()
        playback()
        let player = AVPlayer(url: url)
        defer {
            player.pause()
            player.replaceCurrentItem(with: nil)
        }
        player.play()
        let deadline = ContinuousClock.now + .seconds(10)
        while let item = player.currentItem, item.status != .failed, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(90))
            if item.duration.seconds.isFinite, item.duration.seconds > 0 {
                let fraction = item.currentTime().seconds / item.duration.seconds
                if fraction.isFinite { progress(min(1, max(0, fraction)), 0) }
                if fraction >= 0.99 { return }
            }
        }
        throw CaptureIssue.device
    }
}
