import AppKit

/// A flipped view makes the selected rectangle directly usable as SCStreamConfiguration.sourceRect.
@MainActor
final class RegionPicker: NSPanel {
    private var continuation: CheckedContinuation<CGRect, Error>?
    override var canBecomeKey: Bool { true }

    static func choose(on screen: NSScreen) async throws -> CGRect {
        let panel = RegionPicker(
            contentRect: screen.frame, styleMask: .borderless,
            backing: .buffered, defer: false)
        panel.level = .screenSaver
        panel.worksWhenModal = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.hasShadow = false
        panel.backgroundColor = .clear
        let view = Selection(frame: CGRect(origin: .zero, size: screen.frame.size))
        view.finish = { [weak panel] rect in panel?.complete(rect) }
        panel.contentView = view
        panel.setFrame(screen.frame, display: false)
        // Show the content that will be captured underneath Screenly's own window.
        let studio = NSApp.mainWindow
        studio?.orderOut(nil)
        defer {
            if NSApp.isActive { studio?.makeKeyAndOrderFront(nil) } else { studio?.orderFront(nil) }
        }
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                panel.continuation = continuation
                NSApp.activate()
                panel.makeKeyAndOrderFront(nil)
                panel.makeFirstResponder(view)
            }
        } onCancel: {
            Task { @MainActor in panel.complete(nil) }
        }
    }

    override func resignKey() {
        super.resignKey()
        complete(nil)
    }

    private func complete(_ rect: CGRect?) {
        guard let continuation else { return }
        self.continuation = nil
        orderOut(nil)
        if let rect { continuation.resume(returning: rect) } else { continuation.resume(throwing: CancellationError()) }
    }
}

@MainActor
private final class Selection: NSView {
    var finish: ((CGRect?) -> Void)?
    private var anchor: CGPoint?
    private var selection: CGRect = .zero { didSet { needsDisplay = true } }
    override var acceptsFirstResponder: Bool { true }
    override var isFlipped: Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func cancelOperation(_ sender: Any?) { finish?(nil) }
    override func rightMouseDown(with event: NSEvent) { finish?(nil) }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { finish?(nil) } else { super.keyDown(with: event) }
    }

    override func mouseDown(with event: NSEvent) {
        anchor = convert(event.locationInWindow, from: nil)
        selection = .zero
    }

    override func mouseDragged(with event: NSEvent) {
        guard let anchor else { return }
        let end = convert(event.locationInWindow, from: nil)
        selection = CGRect(x: anchor.x, y: anchor.y, width: end.x - anchor.x, height: end.y - anchor.y)
            .standardized.integral.intersection(bounds)
    }

    override func mouseUp(with event: NSEvent) {
        mouseDragged(with: event)
        anchor = nil
        if selection.width >= 64, selection.height >= 64 { finish?(selection) } else { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.48).setFill()
        bounds.fill(using: .copy)
        if !selection.isEmpty {
            NSColor.clear.setFill()
            selection.fill(using: .copy)
            let border = NSBezierPath(rect: selection.insetBy(dx: -1, dy: -1))
            border.lineWidth = 2
            NSColor.white.setStroke()
            border.stroke()
        }
        let hint: String
        if selection.isEmpty {
            hint = L("Drag to select a recording area   ·   Esc to cancel")
        } else if anchor == nil {
            hint = L("Choose at least 64 × 64 points   ·   Esc to cancel")
        } else {
            hint = "\(Int(selection.width)) × \(Int(selection.height)) pt   ·   " + L("Esc to cancel")
        }
        let text = NSAttributedString(
            string: hint,
            attributes: [
                .foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 14, weight: .medium),
            ])
        let size = text.size()
        let top = !selection.isEmpty && selection.minY < 82 ? bounds.maxY - 78 : 40
        let pill = CGRect(
            x: bounds.midX - size.width / 2 - 16, y: top, width: size.width + 32, height: size.height + 20)
        NSColor.black.withAlphaComponent(0.86).setFill()
        NSBezierPath(roundedRect: pill, xRadius: 14, yRadius: 14).fill()
        text.draw(at: CGPoint(x: pill.minX + 16, y: pill.minY + 10))
    }
}
