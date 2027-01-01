import AppKit
import ScreenlyCore

extension CaptureDrawing.Kind {
    var title: String {
        switch self {
        case .pen: L("Pen")
        case .arrow: L("Arrow")
        case .box: L("Rectangle")
        case .spotlight: L("Spotlight")
        case .blur: L("Temporary blur")
        }
    }

    var symbol: String {
        switch self {
        case .pen: "pencil.tip"
        case .arrow: "arrow.up.right"
        case .box: "rectangle"
        case .spotlight: "scope"
        case .blur: "drop"
        }
    }
}

/// The drawing surface belongs to Screenly, which the screen filter excludes. The editor
/// composites the stored normalized points, keeping the original movie unchanged.
@MainActor
final class RecordingAnnotation {
    private var panel: CanvasPanel?
    private var dismissal: Task<Void, Never>?
    var isActive: Bool { panel?.ignoresMouseEvents == false }

    func close() {
        dismissal?.cancel()
        dismissal = nil
        panel?.orderOut(nil)
        panel = nil
    }

    func show(_ tool: CaptureDrawing.Kind, sequence: RecordingSequence) {
        close()
        guard let frame = sequence.source.annotationBounds, frame.width > 0, frame.height > 0 else { return }
        let canvas = CanvasPanel(
            contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        canvas.isReleasedWhenClosed = false
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.hasShadow = false
        canvas.level = .screenSaver
        canvas.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        let drawing = MarkupView(frame: NSRect(origin: .zero, size: frame.size))
        drawing.tool = tool
        drawing.finished = { [weak self, weak sequence, weak canvas] points in
            guard let self, let sequence, let canvas else { return }
            guard !points.isEmpty else {
                self.close()
                return
            }
            let start = sequence.time
            sequence.add(CaptureDrawing(kind: tool, points: points, start: start, end: start + 3))
            canvas.ignoresMouseEvents = true
            canvas.resignKey()
            self.dismissal = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(3)) } catch { return }
                self?.close()
            }
        }
        canvas.contentView = drawing
        canvas.setFrame(frame, display: false)
        canvas.makeKeyAndOrderFront(nil)
        canvas.makeFirstResponder(drawing)
        self.panel = canvas
    }
}

private final class CanvasPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

private final class MarkupView: NSView {
    var tool = CaptureDrawing.Kind.pen
    var finished: (([CGPoint]) -> Void)?
    var points: [CGPoint] = []
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func cancelOperation(_ sender: Any?) { finished?([]) }
    override func rightMouseDown(with event: NSEvent) { finished?([]) }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { finished?([]) } else { super.keyDown(with: event) }
    }

    override func mouseDown(with event: NSEvent) {
        points = [convert(event.locationInWindow, from: nil)]
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let origin = points.first else { return }
        let position = convert(event.locationInWindow, from: nil)
        let last = CGPoint(x: min(max(0, position.x), bounds.width), y: min(max(0, position.y), bounds.height))
        if tool == .pen {
            if points.count < 3_000 { points.append(last) }
        } else {
            points = [origin, last]
        }
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        mouseDragged(with: event)
        guard points.count > 1 else {
            finished?([])
            return
        }
        finished?(points.map { CGPoint(x: $0.x / bounds.width, y: $0.y / bounds.height) })
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let first = points.first, let last = points.last else {
            NSColor.black.withAlphaComponent(0.04).setFill()
            bounds.fill()
            let hint = NSAttributedString(
                string: tool.title + "  ·  " + L("Drag to draw for 3 seconds. Esc to cancel."),
                attributes: [.foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 14, weight: .medium)])
            let size = hint.size()
            let capsule = NSRect(
                x: bounds.midX - size.width / 2 - 14, y: 16, width: size.width + 28, height: size.height + 16)
            NSColor.black.withAlphaComponent(0.78).setFill()
            NSBezierPath(roundedRect: capsule, xRadius: 14, yRadius: 14).fill()
            hint.draw(at: capsule.origin.applying(CGAffineTransform(translationX: 14, y: 8)))
            return
        }
        let rect = NSRect(x: first.x, y: first.y, width: last.x - first.x, height: last.y - first.y).standardized
        let path = NSBezierPath()
        switch tool {
        case .pen:
            path.move(to: first)
            for point in points.dropFirst() { path.line(to: point) }
        case .arrow:
            path.move(to: first)
            path.line(to: last)
            let angle = atan2(last.y - first.y, last.x - first.x)
            for wing in [angle - 0.5, angle + 0.5] {
                path.move(to: last)
                path.line(to: CGPoint(x: last.x - 22 * cos(wing), y: last.y - 22 * sin(wing)))
            }
        case .box: path.appendRect(rect)
        case .spotlight:
            NSColor.black.withAlphaComponent(0.55).setFill()
            path.appendRect(bounds)
            path.appendOval(in: rect)
            path.windingRule = .evenOdd
            path.fill()
            return
        case .blur:
            NSColor.darkGray.setFill()
            rect.fill()
            return
        }
        NSColor.systemRed.setStroke()
        path.lineWidth = 5
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }
}
