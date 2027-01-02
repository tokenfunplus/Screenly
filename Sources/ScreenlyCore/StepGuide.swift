import Foundation

public enum GuideMarker: String, Codable, Sendable {
    case arrow, number, callout
}

/// A secondary click target. Store the step identifier so a reorder does not change the link.
public struct GuideHotspot: Codable, Equatable, Sendable, Identifiable {
    public var id = UUID()
    public var point: CGPoint
    public var destination: UUID

    public init(point: CGPoint, destination: UUID) {
        self.point = point
        self.destination = destination
    }
}

/// Only editing decisions are persisted. Every screenshot is rendered again with current masks.
public struct GuideStep: Codable, Equatable, Identifiable, Sendable {
    public var id = UUID()
    /// Seconds in the original recording. The point uses the top-left origin.
    public var time: Double
    public var point: CGPoint?
    public var text: String
    public var needsReview: Bool?
    public var marker: GuideMarker?
    public var cropZoom: Double?
    public var destination: UUID?
    public var branches: [GuideHotspot]?

    public init(time: Double, point: CGPoint? = nil, text: String) {
        self.time = time
        self.point = point
        self.text = text
    }

    public func isValid(duration: Double) -> Bool {
        guard time.isFinite, time >= 0, time < duration else { return false }
        let links = branches ?? []
        guard Self.valid(point), (1...3).contains(cropZoom ?? 1), links.count <= Self.maximumBranches,
            Set(links.map(\.id)).count == links.count, links.allSatisfy({ $0.id != id })
        else { return false }
        return links.allSatisfy { Self.valid($0.point) }
    }

    public static let maximumBranches = 6

    private static func valid(_ point: CGPoint?) -> Bool {
        guard let point else { return true }
        return (0...1).contains(point.x) && (0...1).contains(point.y)
    }

    /// A square in normalized coordinates preserves the recording's aspect ratio.
    /// Keep all targets in frame even if that means zooming out a little.
    public var viewport: CGRect {
        var points = (branches ?? []).map(\.point)
        if let point { points.append(point) }
        guard let seed = points.first, let zoom = cropZoom, (1...3).contains(zoom) else {
            return CGRect(x: 0, y: 0, width: 1, height: 1)
        }
        var left = seed.x
        var right = seed.x
        var top = seed.y
        var bottom = seed.y
        for point in points.dropFirst() {
            left = min(left, point.x)
            right = max(right, point.x)
            top = min(top, point.y)
            bottom = max(bottom, point.y)
        }
        let side = min(1, max(CGFloat(1 / zoom), right - left + 0.18, bottom - top + 0.18))
        return CGRect(
            x: min(max(0, (left + right - side) / 2), 1 - side),
            y: min(max(0, (top + bottom - side) / 2), 1 - side),
            width: side, height: side)
    }

    public func sourcePoint(_ displayed: CGPoint) -> CGPoint {
        let rect = viewport
        return CGPoint(
            x: min(1, max(0, rect.minX + displayed.x * rect.width)),
            y: min(1, max(0, rect.minY + displayed.y * rect.height)))
    }

    public func displayPoint(_ source: CGPoint) -> CGPoint {
        let rect = viewport
        return CGPoint(
            x: min(1, max(0, (source.x - rect.minX) / rect.width)),
            y: min(1, max(0, (source.y - rect.minY) / rect.height)))
    }

    /// Return only links which can be followed in the displayed sequence.
    public func targets(in steps: [GuideStep]) -> [GuideHotspot] {
        let ids = Set(steps.map(\.id)).subtracting([id])
        var result = (branches ?? []).filter { ids.contains($0.destination) }
        if let point, let i = steps.firstIndex(where: { $0.id == id }) {
            let next =
                destination.flatMap { ids.contains($0) ? $0 : nil }
                ?? (steps.indices.contains(i + 1) ? steps[i + 1].id : nil)
            if let next {
                var primary = GuideHotspot(point: point, destination: next)
                primary.id = id
                result.insert(primary, at: 0)
            }
        }
        return result
    }
}

public struct StepGuide: Codable, Equatable, Sendable {
    public var title: String
    public var steps: [GuideStep]
    public var language: String?
    public var useBrand: Bool?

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
        // Omitting a target cannot reveal that step or cause a jump to the wrong one.
        let ids = Set(result.steps.map(\.id))
        for i in result.steps.indices {
            if let target = result.steps[i].destination, !ids.contains(target) {
                result.steps[i].destination = nil
            }
            result.steps[i].branches?.removeAll { !ids.contains($0.destination) }
        }
        return result
    }

    /// Merge descriptions without changing source frames or reviving hidden steps.
    public mutating func merge(_ id: UUID, with following: UUID) {
        guard id != following, let a = steps.firstIndex(where: { $0.id == id }),
            let b = steps.firstIndex(where: { $0.id == following })
        else { return }
        let combined = [steps[a].text, steps[b].text].filter { !$0.isEmpty }.joined(separator: " ")
        guard combined.count <= 1200 else { return }
        steps[a].text = combined
        if steps[a].destination == following { steps[a].destination = steps[b].destination }
        remove(following, redirect: id)
    }

    public mutating func remove(_ id: UUID, redirect: UUID? = nil) {
        steps.removeAll { $0.id == id }
        for index in steps.indices {
            let own = steps[index].id
            if steps[index].destination == id { steps[index].destination = redirect }
            if steps[index].destination == own { steps[index].destination = nil }
            if let redirect {
                steps[index].branches = steps[index].branches?.map { link in
                    var updated = link
                    if link.destination == id { updated.destination = redirect }
                    return updated
                }
            }
            steps[index].branches?.removeAll { $0.destination == id || $0.destination == own }
        }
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
