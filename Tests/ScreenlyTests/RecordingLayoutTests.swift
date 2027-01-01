import AppKit
import ScreenlyCore
import SwiftUI
import XCTest

@testable import Screenly

/// Check the full set of controls at the minimum studio size without presenting a window,
/// registering hot keys or asking for recording permissions.
@MainActor
final class RecordingLayoutTests: XCTestCase {
    func testAllInspectorTabsFitWithTimeline() async {
        _ = NSApplication.shared
        let studio = Studio()
        let size = CGSize(width: 1050, height: 656)
        let source = URL(fileURLWithPath: "/synthetic.mov")
        let edit = Edit(source: source, duration: 20, captions: [.init(start: 0, end: 5, text: "Demo walkthrough.")])
        let editor = Editor(
            project: Project(edit: edit), file: source.deletingPathExtension().appendingPathExtension("json"))
        for tab in 0...5 {
            editor.tab = tab
            let controller = NSHostingController(
                rootView: EditingRoom(studio: studio, editor: editor, cove: studio.cove))
            let proposed = controller.sizeThatFits(in: size)
            XCTAssertLessThanOrEqual(proposed.width, size.width, "Tab \(tab)")
            XCTAssertLessThanOrEqual(proposed.height, size.height, "Tab \(tab)")
        }
    }

    func testMinimumWindowAndExpandedPreferencesFit() async {
        _ = NSApplication.shared
        let studio = Studio()
        let size = CGSize(width: 1050, height: 656)
        func fits<Content: View>(_ view: Content) {
            let controller = NSHostingController(rootView: view)
            let result = controller.sizeThatFits(in: size)
            XCTAssertGreaterThan(result.width, 0)
            XCTAssertGreaterThan(result.height, 0)
            XCTAssertLessThanOrEqual(result.width, size.width)
            XCTAssertLessThanOrEqual(result.height, size.height)
        }
        studio.recent = nil
        studio.globalKeys = true
        fits(RecorderView(studio: studio))
        fits(RecordingPreferences(studio: studio))
        studio.phase = .preparing
        studio.countdownLeft = 2
        fits(RecordingControls(studio: studio))
        studio.countdownLeft = 0
        studio.phase = .paused
        fits(RecordingControls(studio: studio))
        XCTAssertTrue(studio.recordingActive)
        XCTAssertFalse(studio.canNavigate)
    }
}
