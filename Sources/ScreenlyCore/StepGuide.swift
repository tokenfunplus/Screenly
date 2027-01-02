import Foundation

/// Only editing decisions are persisted. Every screenshot is rendered again with current masks.
public struct GuideStep: Codable, Equatable, Identifiable, Sendable {
    public var id = UUID()
    /// Seconds in the original recording. The point uses the top-left origin.
    public var time: Double
    public var point: CGPoint?
    public var text: String

    public init(time: Double, point: CGPoint? = nil, text: String) {
        self.time = time
        self.point = point
        self.text = text
    }

    public func isValid(duration: Double) -> Bool {
        guard time.isFinite, time >= 0, time < duration else { return false }
        guard let point else { return true }
        return (0...1).contains(point.x) && (0...1).contains(point.y)
    }
}

public struct StepGuide: Codable, Equatable, Sendable {
    public var title: String
    public var steps: [GuideStep]
    public var language: String?

    public init(title: String, steps: [GuideStep]) {
        self.title = title
        self.steps = steps
    }

    func isValid(duration: Double) -> Bool {
        Set(steps.map(\.id)).count == steps.count && steps.allSatisfy { $0.isValid(duration: duration) }
    }

    /// Keep hidden steps for undo and trim restoration, but never display or export them.
    public func visible(in edit: Edit) -> StepGuide {
        let kept = edit.kept
        var result = self
        result.steps = steps.filter { step in
            kept.contains { $0.start <= step.time && step.time < $0.end }
        }
        return result
    }

    public var ready: Bool {
        !steps.isEmpty && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public mutating func update(_ id: UUID, change: (inout GuideStep) -> Void) {
        guard let index = steps.firstIndex(where: { $0.id == id }) else { return }
        change(&steps[index])
    }

    public mutating func insert(_ step: GuideStep, after id: UUID?) {
        let position = id.flatMap { key in steps.firstIndex { $0.id == key } }.map { $0 + 1 } ?? steps.count
        steps.insert(step, at: position)
    }

    public mutating func swap(_ id: UUID, with other: UUID) {
        guard let a = steps.firstIndex(where: { $0.id == id }), let b = steps.firstIndex(where: { $0.id == other })
        else { return }
        steps.swapAt(a, b)
    }

    public static func isSensitive(_ text: String, terms: [String]) -> Bool {
        FrameReview.sensitive(text, terms: terms)
    }
}
