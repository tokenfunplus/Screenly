import Foundation

public enum InterfaceLanguage: String, CaseIterable {
    case system
    case english = "en"
    case chinese = "zh-Hans"
    case japanese = "ja"

    public var displayName: String {
        switch self {
        case .system: L("System")
        case .english: "English"
        case .chinese: "\u{7B80}\u{4F53}\u{4E2D}\u{6587}"
        case .japanese: "\u{65E5}\u{672C}\u{8A9E}"
        }
    }

    public static var current: Self {
        Self(rawValue: UserDefaults.standard.string(forKey: "interfaceLanguage") ?? "") ?? .system
    }

    public var resolved: String {
        if self != .system { return rawValue }
        for language in Locale.preferredLanguages {
            guard let code = language.split(separator: "-").first else { continue }
            if code == "zh" { return "zh-Hans" }
            if code == "ja" || code == "en" { return String(code) }
        }
        return "en"
    }

    private static let bundles: [String: Bundle] = {
        var result = [String: Bundle]()
        for code in ["en", "zh-Hans", "ja"] {
            if let url = Bundle.main.url(forResource: code, withExtension: "lproj") {
                result[code] = Bundle(url: url)
            }
        }
        return result
    }()

    public func string(_ key: String) -> String {
        Self.bundles[resolved]?.localizedString(forKey: key, value: key, table: nil) ?? key
    }
}

public func L(_ key: String) -> String {
    InterfaceLanguage.current.string(key)
}

public func localizedFormat(_ key: String, _ arguments: CVarArg...) -> String {
    String(format: L(key), arguments: arguments)
}
