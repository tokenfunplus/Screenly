import AppKit
import XCTest

@testable import Screenly

final class AppLifecycleTests: XCTestCase {
    @MainActor
    func testHidingStudioForMenuBarRecordingKeepsAppAlive() async {
        let delegate = AppDelegate()
        for phase in [Phase.preparing, .recording, .stopping] {
            delegate.studio.phase = phase
            XCTAssertFalse(
                delegate.applicationShouldTerminateAfterLastWindowClosed(.shared),
                "Closing the studio during \(phase) must not trigger termination.")
        }
        delegate.studio.phase = .idle
        XCTAssertTrue(delegate.applicationShouldTerminateAfterLastWindowClosed(.shared))
    }

    @MainActor
    func testLastWindowCanCloseDuringBackgroundWorkWithoutQuitting() async {
        let delegate = AppDelegate()
        delegate.studio.operation = "Opening movie"
        XCTAssertFalse(delegate.applicationShouldTerminateAfterLastWindowClosed(.shared))
        delegate.studio.operation = nil
        XCTAssertTrue(delegate.applicationShouldTerminateAfterLastWindowClosed(.shared))
    }
}
