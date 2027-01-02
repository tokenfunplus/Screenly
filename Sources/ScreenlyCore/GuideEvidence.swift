import Foundation
import ImageIO

extension GuideFrames {
    /// Read text from the same masked picture used for guide review.
    public func safeLabels(_ step: GuideStep) async throws -> String {
        let data = try await png(for: step, annotated: false)
        guard let src = CGImageSourceCreateWithData(data as CFData, nil),
            let image = CGImageSourceCreateImageAtIndex(src, 0, nil)
        else { throw CreativeIssue.invalid }
        let words = try FrameReview.recognize(image, faces: false).compactMap { $0.1 }
            .filter { !StepGuide.isSensitive($0, terms: []) }
        return String(words.prefix(25).joined(separator: " | ").prefix(1400))
    }
}
