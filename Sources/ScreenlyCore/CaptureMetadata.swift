import Foundation

/// Source-time annotations. Coordinates are normalized to the top left of the captured picture.
public struct CaptureDrawing: Codable, Equatable, Sendable {
    public enum Kind: String, CaseIterable, Codable, Sendable {
        case pen, arrow, box, spotlight, blur
    }
    public var kind: Kind
    public var points: [CGPoint]
    public var start: Double
    public var end: Double

    public init(kind: Kind, points: [CGPoint], start: Double, end: Double) {
        self.kind = kind
        self.points = points
        self.start = start
        self.end = end
    }
}

public struct CursorInteraction: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case drag, scroll, typingFocus }
    public var time: Double
    public var kind: Kind
    public var x: Double
    public var y: Double

    public init(time: Double, kind: Kind, x: Double, y: Double) {
        self.time = time
        self.kind = kind
        self.x = x
        self.y = y
    }
}

public struct CaptureMetadata: Codable, Equatable, Sendable {
    public var camera: URL?
    public var markers: [Double]
    public var focus: [PointerSample]? = nil
    public var shortcuts: [Caption]
    public var drawings: [CaptureDrawing]
    public var independentCursor: Bool?
    public var interactions: [CursorInteraction]?
    public var fps: Int

    public init(
        camera: URL? = nil, markers: [Double] = [], shortcuts: [Caption] = [],
        drawings: [CaptureDrawing] = [], fps: Int = 30
    ) {
        self.camera = camera
        self.markers = markers
        self.shortcuts = shortcuts
        self.drawings = drawings
        self.fps = fps
    }
}

public enum RecordingResolution: Int, CaseIterable, Sendable {
    case hd = 1280
    case fullHD = 1920
    case quadHD = 2560
    case retina = 3840

    public func size(for nativeSize: CGSize) -> CGSize {
        let scale = min(1, CGFloat(rawValue) / max(1, nativeSize.width, nativeSize.height))
        func aligned(_ value: CGFloat) -> CGFloat { max(2, floor(value * scale / 2) * 2) }
        return CGSize(width: aligned(nativeSize.width), height: aligned(nativeSize.height))
    }
}

public struct RecordingOptions: Sendable {
    public var resolution: RecordingResolution = .retina
    public var fps = 30
    public var camera = false
    public var cameraID: String?
    public var microphoneID: String?
    public var independentCursor = true
    public var cleanDesktop = false
    public var showShortcuts = false
    public var inputFocus = false

    public init() {}
}
