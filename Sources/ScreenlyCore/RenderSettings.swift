import Foundation

public enum CanvasAspect: String, Codable, CaseIterable, Sendable {
    case source = "Original size"
    case landscape = "16:9"
    case portrait = "9:16"
    case square = "1:1"
    case classic = "4:3"
    case vertical = "3:4"

    var ratio: Double? {
        switch self {
        case .source: nil
        case .landscape: 16.0 / 9
        case .portrait: 9.0 / 16
        case .square: 1
        case .classic: 4.0 / 3
        case .vertical: 3.0 / 4
        }
    }
}

public enum CameraPreset: String, Codable, CaseIterable, Sendable {
    case natural = "Natural"
    case cinematic = "Cinematic"
    case tutorial = "Tutorial"
}

public enum CameraCurve: String, Codable, CaseIterable, Sendable {
    case smooth = "Smooth"
    case linear = "Linear"
    case gentle = "Gentle"
}

public enum CameraEffect: String, Codable, CaseIterable, Sendable {
    case plain = "Unchanged"
    case blur = "Blur background"
    case cutout = "Cutout"
}

public enum CameraCorner: String, Codable, CaseIterable, Sendable {
    case topLeft = "Top left"
    case topRight = "Top right"
    case bottomLeft = "Bottom left"
    case bottomRight = "Bottom right"
}

public enum CaptionFace: String, Codable, CaseIterable, Sendable {
    case sans = "HelveticaNeue-Medium"
    case bold = "AvenirNext-Bold"
    case serif = "Georgia-Bold"
    case mono = "Menlo-Bold"
}

public enum PointerColor: String, Codable, CaseIterable, Sendable {
    case gold = "Gold"
    case violet = "Violet"
    case mint = "Mint"
    case white = "White"
}

public struct ZoomKeyframe: Codable, Equatable, Sendable {
    public var time: Double
    public var x: Double
    public var y: Double
    public var zoom: Double
    public var directed: Bool?

    public init(time: Double, x: Double, y: Double, zoom: Double) {
        self.time = time
        self.x = x
        self.y = y
        self.zoom = zoom
    }
}

/// Source coordinates, in fractions from the top-left. Applied before crop or camera zoom.
public struct PrivacyMask: Codable, Equatable, Sendable {
    public enum Effect: String, Codable, Sendable {
        case gaussian, solid
    }

    /// Only detected regions move. Manual and legacy masks have no path.
    public var path: [Position]?
    /// Existing masks default to opaque coverage, including projects saved before effect selection.
    public var effect: Effect?
    public var start: Double
    public var end: Double
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(start: Double, end: Double, x: Double, y: Double, width: Double, height: Double, effect: Effect? = nil)
    {
        self.effect = effect
        self.start = start
        self.end = end
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

public struct Voiceover: Codable, Equatable, Sendable {
    public var url: URL
    public var start: Double
    public var end: Double

    public init(url: URL, start: Double, end: Double) {
        self.url = url
        self.start = start
        self.end = end
    }
}

public struct SoundSettings: Codable, Equatable, Sendable {
    public var level = 1.0
    public var secondary = 1.0
    public var narration = 1.0
    public var underVoice = 0.0
    public var denoise = false
    public var levelSpeech = false
    public var reduceEcho = false

    public init() {}
}

public enum VideoCodec: String, Codable, Sendable, CaseIterable {
    case avc = "H.264"
    case hevc = "HEVC"
}

public struct DeliveryOptions: Codable, Equatable, Sendable {
    public var longEdge: Int
    public var frameRate: Int
    public var codec: VideoCodec
    public var megabits: Int

    public init(longEdge: Int = 3840, frameRate: Int = 30, codec: VideoCodec = .avc, megabits: Int = 0) {
        self.longEdge = longEdge
        self.frameRate = frameRate
        self.codec = codec
        self.megabits = megabits
    }

    func renderSize(original: CGSize, aspect: CanvasAspect?) -> CGSize {
        let edge = min(CGFloat(max(2, min(3840, longEdge))), max(original.width, original.height))
        let ratio = aspect?.ratio ?? (original.width / max(1, original.height))
        let width = ratio >= 1 ? edge : edge * ratio
        let height = ratio <= 1 ? edge : edge / ratio
        func even(_ value: CGFloat) -> CGFloat { max(2, (value / 2).rounded() * 2) }
        return CGSize(width: even(width), height: even(height))
    }
}
