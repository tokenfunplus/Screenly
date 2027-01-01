import AVFoundation
import ImageIO
import UniformTypeIdentifiers
import Vision

/// Samples the original track locally. No frame, OCR output or face data is written to disk.
public actor FrameReview {
    private let generator: AVAssetImageGenerator

    public init(url: URL, edge: Int = 1600) {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: edge, height: edge)
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.12, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = generator.requestedTimeToleranceBefore
        self.generator = generator
    }

    func frame(_ seconds: Double) async throws -> CGImage {
        try Task.checkCancellation()
        return try await generator.image(at: CMTime(seconds: max(0, seconds), preferredTimescale: 600)).image
    }

    public func png(at seconds: Double) async throws -> Data {
        let data = NSMutableData()
        guard let writer = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            throw CreativeIssue.invalid
        }
        CGImageDestinationAddImage(writer, try await frame(seconds), nil)
        guard CGImageDestinationFinalize(writer) else { throw CreativeIssue.invalid }
        return data as Data
    }

    private static func recognize(_ image: CGImage, faces: Bool) throws -> [(CGRect, String?)] {
        let text = VNRecognizeTextRequest()
        text.recognitionLevel = .accurate
        text.automaticallyDetectsLanguage = true
        text.usesLanguageCorrection = false
        let face = VNDetectFaceRectanglesRequest()
        let requests: [VNRequest] = faces ? [text, face] : [text]
        try VNImageRequestHandler(cgImage: image).perform(requests)
        var result = [(CGRect, String?)]()
        for observation in text.results ?? [] {
            if let label = observation.topCandidates(1).first {
                result.append((observation.boundingBox, label.string))
            }
        }
        for observation in face.results ?? [] { result.append((observation.boundingBox, nil)) }
        return result
    }

    public func labels(at seconds: Double) async throws -> String {
        let image = try await frame(seconds)
        return try Self.recognize(image, faces: false).compactMap { $0.1 }.prefix(35).joined(separator: " | ")
    }

    static func sensitive(_ label: String, terms: [String]) -> Bool {
        if terms.contains(where: { !$0.isEmpty && label.localizedCaseInsensitiveContains($0) }) { return true }
        return label.range(
            of:
                #"(?i)(?:\S+@\S+\.\S+|(?:\+?\d[\s().-]*){7,19}|(?:password|bearer|api[ _-]?key|token)\s*[:= ]\s*\S+|(?:sk-|gh[pousr]_|github_pat_|AKIA)[A-Za-z0-9_\-]{8,}|https?://\S+[?&]\S+)"#,
            options: .regularExpression) != nil
    }

    static func mask(
        rect: CGRect, seconds: Double, interval: Double, duration: Double, effect: PrivacyMask.Effect = .gaussian
    ) -> PrivacyMask {
        let box = rect.insetBy(dx: -0.012, dy: -0.014).intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
        return PrivacyMask(
            start: max(0, seconds - interval), end: min(duration, seconds + interval),
            x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height, effect: effect)
    }

    public func scan(edit: Edit, faces: Bool, terms: [String], progress: @Sendable (Double) -> Void) async throws
        -> [PrivacyMask]
    {
        let interval = 0.125
        var results = [PrivacyMask]()
        let previousTolerance = generator.requestedTimeToleranceAfter
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        defer {
            generator.requestedTimeToleranceBefore = previousTolerance
            generator.requestedTimeToleranceAfter = previousTolerance
        }
        let total = max(0.001, edit.kept.reduce(0) { $0 + $1.duration })
        var completed = 0.0
        for span in edit.kept {
            var tracker = MaskTracker(interval: interval, span: span)
            var previous = [UInt8]()
            var boxes = [(CGRect, String?)]()
            var lastScan = -Double.infinity
            // Use a stable source-time grid across trims, cuts and rescans.
            let origin = floor(span.start / interval) * interval
            let steps = max(1, Int(ceil((span.end - origin) / interval)))
            for i in 0..<steps {
                let time = max(span.start, origin + Double(i) * interval)
                let image: CGImage
                do {
                    image = try await frame(time)
                } catch {
                    try Task.checkCancellation()
                    // An audio-only encoder tail may extend slightly past the picture.
                    guard edit.duration - time <= 0.1 && i > 0 else { throw error }
                    tracker.observe(boxes, at: time, terms: terms)
                    break
                }
                let pixels = Self.pixels(image)
                if time - lastScan >= 0.75 || zip(pixels, previous).contains(where: { abs(Int($0) - Int($1)) > 5 }) {
                    boxes = try autoreleasepool { try Self.recognize(image, faces: faces) }
                    previous = pixels
                    lastScan = time
                }
                tracker.observe(boxes, at: time, terms: terms)
                progress(min(1, (completed + min(span.duration, time - span.start + interval)) / total))
            }
            results += tracker.results
            completed += span.duration
        }
        try Task.checkCancellation()
        return results
    }

    static func pixels(_ image: CGImage) -> [UInt8] {
        var data = [UInt8](repeating: 0, count: 64 * 36)
        data.withUnsafeMutableBytes { ptr in
            let ctx = CGContext(
                data: ptr.baseAddress, width: 64, height: 36, bitsPerComponent: 8, bytesPerRow: 64,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
            ctx?.draw(image, in: CGRect(x: 0, y: 0, width: 64, height: 36))
        }
        return data
    }

    /// Protect screen changes inside quiet operations. Sampling is conservative on decode failures.
    public func activity(in ranges: [TimeSpan]) async throws -> [Double] {
        var moments = [Double]()
        for range in ranges where range.duration > 0.35 {
            try Task.checkCancellation()
            var previous = [UInt8]()
            let count = min(30, max(2, Int(ceil(range.duration / 0.65))))
            for i in 0...count {
                let t = range.start + (range.duration - 0.05) * Double(i) / Double(count)
                let image: CGImage
                do { image = try await frame(t) } catch {
                    try Task.checkCancellation()
                    moments.append(t)
                    break
                }
                let now = Self.pixels(image)
                if !previous.isEmpty && zip(previous, now).filter({ abs(Int($0) - Int($1)) > 24 }).count > 24 {
                    moments.append(t)
                    break
                }
                previous = now
            }
        }
        return moments
    }
}

extension Edit {
    /// Return only material still visible on the current timeline, with stable source IDs.
    public var spokenLines: [Int] {
        let ranges = kept
        var cursor = 0
        return captions.indices.filter { i in
            let c = captions[i]
            while cursor < ranges.count && ranges[cursor].end <= c.start { cursor += 1 }
            return cursor < ranges.count && ranges[cursor].start < c.end
                && !c.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    public var scenes: [TimeSpan] {
        kept.flatMap { span -> [TimeSpan] in
            guard span.duration >= 0.4 else { return [] }
            let steps = max(1, Int(ceil(span.duration / 8)))
            let length = span.duration / Double(steps)
            return (0..<steps).map { i in
                TimeSpan(
                    start: span.start + Double(i) * length, end: min(span.end, span.start + Double(i + 1) * length))
            }
        }
    }

    public func sceneMoment(_ span: TimeSpan) -> Double {
        if let click = clicks.first(where: { $0.time >= span.start && $0.time < span.end }) {
            return min(span.end - 0.08, click.time + 0.4)
        }
        return (span.start + span.end) * 0.5
    }
}
