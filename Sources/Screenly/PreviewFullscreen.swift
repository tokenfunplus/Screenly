import AVKit
import AppKit
import ScreenlyCore

@MainActor
final class PreviewFullscreen: NSObject, NSWindowDelegate {
    private let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 960, height: 540),
        styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
    private let view = AVPlayerView()

    override init() {
        super.init()
        window.title = L("Full screen preview")
        window.collectionBehavior = [.fullScreenPrimary]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.backgroundColor = .black
        window.contentView = view
        view.controlsStyle = .floating
        view.showsFullScreenToggleButton = false
    }

    func show(_ player: AVPlayer) {
        view.player = player
        window.center()
        window.makeKeyAndOrderFront(nil)
        if !window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil) }
    }

    func windowDidExitFullScreen(_ notification: Notification) { close() }
    func windowWillClose(_ notification: Notification) { view.player = nil }
    func close() {
        view.player = nil
        if window.isVisible { window.close() }
    }
}
