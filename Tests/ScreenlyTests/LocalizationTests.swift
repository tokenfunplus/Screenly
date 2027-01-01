import ScreenlyCore
import XCTest

final class LocalizationTests: XCTestCase {
    private func read(_ language: String, table: String = "Localizable") throws -> [String: String] {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Resources")
        let data = try Data(contentsOf: root.appendingPathComponent("\(language).lproj/\(table).strings"))
        return try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
    }

    func testKeysAndPlaceholdersMatchEnglish() throws {
        let english = try read("en")
        XCTAssertGreaterThan(english.count, 140)
        for language in ["zh-Hans", "ja"] {
            let translations = try read(language)
            XCTAssertEqual(Set(translations.keys), Set(english.keys))
            for (key, value) in translations {
                XCTAssertFalse(value.isEmpty, key)
                XCTAssertEqual(
                    key.matches(of: #/%[.0-9]*[dfu@]/#).map { String($0.output) },
                    value.matches(of: #/%[.0-9]*[dfu@]/#).map { String($0.output) }, key)
            }
        }
    }

    func testDecodedLanguageNamesAndPermissions() throws {
        XCTAssertEqual(try read("zh-Hans")["Chinese"], "\u{4E2D}\u{6587}")
        XCTAssertEqual(try read("ja")["Japanese"], InterfaceLanguage.japanese.displayName)
        for language in ["en", "zh-Hans", "ja"] {
            let permissions = try read(language, table: "InfoPlist")
            for key in ["NSScreenCaptureUsageDescription", "NSMicrophoneUsageDescription", "NSCameraUsageDescription"] {
                XCTAssertFalse(try XCTUnwrap(permissions[key]).isEmpty)
            }
        }
    }
}
