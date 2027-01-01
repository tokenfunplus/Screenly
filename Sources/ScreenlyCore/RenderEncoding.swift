import AVFoundation

extension Renderer {
    /// Custom bitrate mode uses a bounded reader/writer pump instead of a second transcode.
    static func encodeMP4(
        _ movie: Movie, to url: URL, options: DeliveryOptions,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        let reader = try AVAssetReader(asset: movie.asset)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        writer.shouldOptimizeForNetworkUse = true
        let duration = try await movie.asset.load(.duration)
        let video = AVAssetReaderVideoCompositionOutput(
            videoTracks: movie.asset.tracks(withMediaType: .video),
            videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        video.videoComposition = movie.video
        video.alwaysCopiesSampleData = false
        let encoder = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoWidthKey: Int(movie.video.renderSize.width),
                AVVideoHeightKey: Int(movie.video.renderSize.height),
                AVVideoCodecKey: options.codec == .hevc ? AVVideoCodecType.hevc : AVVideoCodecType.h264,
                AVVideoCompressionPropertiesKey: [
                    AVVideoAverageBitRateKey: min(160, max(1, options.megabits)) * 1_000_000
                ],
            ])
        var pipes: [(AVAssetReaderOutput, AVAssetWriterInput)] = [(video, encoder)]
        let audioTracks = movie.asset.tracks(withMediaType: .audio)
        if !audioTracks.isEmpty {
            let audio = AVAssetReaderAudioMixOutput(
                audioTracks: audioTracks, audioSettings: [AVFormatIDKey: kAudioFormatLinearPCM])
            audio.audioMix = movie.mix
            let input = AVAssetWriterInput(
                mediaType: .audio,
                outputSettings: [
                    AVFormatIDKey: kAudioFormatMPEG4AAC, AVNumberOfChannelsKey: 2, AVSampleRateKey: 48_000,
                    AVEncoderBitRateKey: 192_000,
                ])
            pipes.append((audio, input))
        }
        for (output, input) in pipes {
            guard reader.canAdd(output), writer.canAdd(input) else { throw RenderError.unsupported }
            reader.add(output)
            writer.add(input)
        }
        guard reader.startReading(), writer.startWriting() else {
            throw reader.error ?? writer.error ?? RenderError.unsupported
        }
        defer {
            if reader.status == .reading { reader.cancelReading() }
            if writer.status == .writing { writer.cancelWriting() }
        }
        writer.startSession(atSourceTime: .zero)
        var lastProgress = -1.0
        while !pipes.isEmpty {
            try Task.checkCancellation()
            guard writer.status == .writing else { throw writer.error ?? RenderError.unsupported }
            var advanced = false
            for i in pipes.indices.reversed() where pipes[i].1.isReadyForMoreMediaData {
                let (output, input) = pipes[i]
                try autoreleasepool {
                    if let sample = output.copyNextSampleBuffer() {
                        guard input.append(sample) else { throw writer.error ?? RenderError.unsupported }
                        let stamp = CMSampleBufferGetPresentationTimeStamp(sample).seconds
                        if input.mediaType == .video, stamp > lastProgress + 0.12 {
                            progress(min(0.99, max(0, stamp / duration.seconds)))
                            lastProgress = stamp
                        }
                    } else {
                        if let error = reader.error { throw error }
                        input.markAsFinished()
                        pipes.remove(at: i)
                    }
                }
                advanced = true
            }
            if !advanced { try await Task.sleep(for: .milliseconds(2)) }
        }
        writer.endSession(atSourceTime: duration)
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? RenderError.unsupported }
    }
}
