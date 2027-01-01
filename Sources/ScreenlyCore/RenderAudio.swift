import AVFoundation
import MediaToolbox

enum RenderAudio {
    static func install(edit: Edit, on timeline: AVMutableComposition) async throws -> AVAudioMix? {
        let tracks = timeline.tracks(withMediaType: .audio)
        let clips = (edit.voiceovers ?? []).sorted { $0.start < $1.start }
        if clips.isEmpty, tracks.count < 2, edit.audio == nil { return nil }
        let settings = edit.audio ?? SoundSettings()
        let mix = AVMutableAudioMix()
        var inputs = tracks.enumerated().map { index, track in
            let input = AVMutableAudioMixInputParameters(track: track)
            let volume = Float(index == 0 ? settings.level : settings.secondary) / Float(tracks.count).squareRoot()
            input.setVolume(volume, at: .zero)
            if settings.denoise || settings.levelSpeech || settings.reduceEcho {
                input.audioTapProcessor = SpeechProcessor.tap(settings)
            }
            return input
        }
        var narration: AVMutableCompositionTrack?
        let ranges = edit.playbackRanges
        var previousEnd = 0.0
        var next = 0
        for clip in clips {
            try Task.checkCancellation()
            guard clip.url.isFileURL, clip.start >= previousEnd, clip.end > clip.start else { throw RenderError.voice }
            previousEnd = clip.end
            while next < ranges.count && ranges[next].span.end <= clip.start { next += 1 }
            let visible = ranges[next...].prefix { $0.span.start < clip.end }
            if visible.isEmpty { continue }
            let asset = AVURLAsset(url: clip.url)
            guard let track = try await asset.loadTracks(withMediaType: .audio).first else { throw RenderError.voice }
            let full = try await track.load(.timeRange)
            guard full.duration.seconds > 0 else { throw RenderError.voice }
            if narration == nil {
                narration = timeline.addMutableTrack(
                    withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
            }
            guard let narration else { throw RenderError.voice }
            let rate = full.duration.seconds / (clip.end - clip.start)
            for range in visible {
                let span = TimeSpan(start: max(clip.start, range.span.start), end: min(clip.end, range.span.end))
                guard span.duration > 0.0001 else { continue }
                let start = Renderer.mediaTime(range.output(at: span.start))
                let end = Renderer.mediaTime(range.output(at: span.end))
                let source = CMTimeRange(
                    start: full.start + Renderer.mediaTime((span.start - clip.start) * rate),
                    end: min(full.end, full.start + Renderer.mediaTime((span.end - clip.start) * rate)))
                guard source.duration > .zero else { continue }
                try narration.insertTimeRange(source, of: track, at: start)
                narration.scaleTimeRange(CMTimeRange(start: start, duration: source.duration), toDuration: end - start)
                for (index, input) in inputs.enumerated() {
                    let volume =
                        Float(index == 0 ? settings.level : settings.secondary) / Float(tracks.count).squareRoot()
                    input.setVolume(Float(settings.underVoice) * volume, at: start)
                    input.setVolume(volume, at: end)
                }
            }
        }
        if let narration {
            let voice = AVMutableAudioMixInputParameters(track: narration)
            voice.audioTimePitchAlgorithm = .timeDomain
            voice.setVolume(Float(settings.narration), at: .zero)
            inputs.append(voice)
        }
        mix.inputParameters = inputs
        return mix
    }
}

/// Independent per-track dynamics. The speech expander attenuates quiet room tone and
/// soft tails. The slow compressor brings up quiet speech without amplifying silence.
final class SpeechProcessor {
    let settings: SoundSettings
    private var envelope: Float = 0
    private var peak: Float = 0
    private var rate: Double = 48000
    private var supported = false
    init(_ settings: SoundSettings) { self.settings = settings }

    static func tap(_ settings: SoundSettings) -> MTAudioProcessingTap? {
        let storage = Unmanaged.passRetained(SpeechProcessor(settings))
        var callbacks = MTAudioProcessingTapCallbacks(
            version: kMTAudioProcessingTapCallbacksVersion_0,
            clientInfo: storage.toOpaque(),
            init: { _, info, out in out.pointee = info },
            finalize: { tap in Unmanaged<SpeechProcessor>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).release() },
            prepare: { tap, _, description in
                let state = SpeechProcessor.from(tap)
                state.rate = description.pointee.mSampleRate
                state.supported =
                    description.pointee.mFormatID == kAudioFormatLinearPCM
                    && description.pointee.mFormatFlags & kAudioFormatFlagIsFloat != 0
                    && description.pointee.mBitsPerChannel == 32
            },
            unprepare: nil,
            process: { tap, count, _, buffers, outFrames, outFlags in
                if MTAudioProcessingTapGetSourceAudio(tap, count, buffers, outFlags, nil, outFrames) != noErr {
                    outFrames.pointee = 0
                    return
                }
                let state = SpeechProcessor.from(tap)
                if state.supported && outFrames.pointee > 0 {
                    state.apply(UnsafeMutableAudioBufferListPointer(buffers), frames: outFrames.pointee)
                }
            })
        var tap: MTAudioProcessingTap?
        guard
            MTAudioProcessingTapCreate(
                kCFAllocatorDefault, &callbacks, kMTAudioProcessingTapCreationFlag_PostEffects, &tap) == noErr
        else {
            storage.release()
            return nil
        }
        return tap
    }

    private static func from(_ tap: MTAudioProcessingTap) -> SpeechProcessor {
        Unmanaged<SpeechProcessor>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).takeUnretainedValue()
    }

    func apply(_ buffers: UnsafeMutableAudioBufferListPointer, frames: Int) {
        var sum: Float = 0
        var count = 0
        for buffer in buffers {
            guard let samples = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
            let n = min(Int(buffer.mDataByteSize) / 4, frames * Int(buffer.mNumberChannels))
            for i in 0..<n { sum += samples[i] * samples[i] }
            count += n
        }
        guard count > 0 else { return }
        let rms = sqrt(sum / Float(count))
        let dt = Double(frames) / max(1, rate)
        peak = max(rms, peak * Float(exp(-dt / 0.34)))
        var target: Float = 1
        if settings.denoise { target *= max(0.06, min(1, (rms - 0.003) / 0.014)) }
        if settings.reduceEcho, rms < 0.25 * peak { target *= max(0.24, rms / max(0.0001, 0.25 * peak)) }
        if settings.levelSpeech && rms > 0.009 { target *= min(2.2, max(0.28, 0.14 / max(peak, 0.04))) }
        let previous = envelope
        envelope = target + (envelope - target) * Float(exp(-dt / (target > envelope ? 0.009 : 0.065)))
        for buffer in buffers {
            guard let samples = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
            let n = min(Int(buffer.mDataByteSize) / 4, frames * Int(buffer.mNumberChannels))
            for i in 0..<n {
                let adjusted = samples[i] * (previous + (envelope - previous) * Float(i + 1) / Float(n))
                samples[i] = max(-0.98, min(0.98, adjusted))
            }
        }
    }
}
