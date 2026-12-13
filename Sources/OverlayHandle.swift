import AppKit
import SwiftUI

struct OverlayHandle: NSViewRepresentable {
    let action: OverlayHandleView.Action

    func makeNSView(context: Context) -> OverlayHandleView {
        OverlayHandleView(action: action)
    }

    func updateNSView(_ nsView: OverlayHandleView, context: Context) {}
}

final class OverlayHandleView: NSView {
    enum Action {
        case move, resize
    }

    private let action: Action
    private var resizeStart: (frame: CGRect, pointer: CGPoint)?

    init(action: Action) {
        self.action = action
        super.init(frame: .zero)
        toolTip = action == .move ? "Drag to move" : "Drag to resize"
    }

    required init?(coder: NSCoder) { nil }

    override var mouseDownCanMoveWindow: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        let cursor: NSCursor
        switch action {
        case .move:
            cursor = .openHand
        case .resize:
            if #available(macOS 15.0, *) {
                cursor = .frameResize(position: .bottomLeft, directions: .all)
            } else {
                cursor = .crosshair
            }
        }
        addCursorRect(bounds, cursor: cursor)
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        switch action {
        case .move:
            window.performDrag(with: event)
        case .resize:
            resizeStart = (window.frame, window.convertPoint(toScreen: event.locationInWindow))
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window, let start = resizeStart else { return }
        let pointer = window.convertPoint(toScreen: event.locationInWindow)
        let width = min(window.maxSize.width, max(window.minSize.width, start.frame.width + start.pointer.x - pointer.x))
        let height = min(window.maxSize.height, max(window.minSize.height, start.frame.height + start.pointer.y - pointer.y))
        let frame = CGRect(x: start.frame.maxX - width, y: start.frame.maxY - height, width: width, height: height)
        window.setFrame(frame, display: true)
    }

    override func mouseUp(with event: NSEvent) {
        resizeStart = nil
    }
}
