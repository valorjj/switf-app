import AppKit
import SwiftUI

final class FloatingPanel: NSPanel {
    init() {
        super.init(contentRect: NSRect(origin: .zero, size: WidgetView.baseSize),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
    }

    /// 창 아래쪽(캐릭터)이 항상 화면 안에 있도록 한다.
    func keepOnScreen() {
        guard let area = (screen ?? NSScreen.main)?.visibleFrame else { return }
        var o = frame.origin
        o.x = min(max(o.x, area.minX), area.maxX - frame.width)
        o.y = min(max(o.y, area.minY), max(area.minY, area.maxY - frame.height))
        setFrameOrigin(o)
    }
}

/// 클릭, 드래그, 우클릭을 구분한다.
final class WidgetHostingView: NSHostingView<WidgetView> {
    var onClick: (() -> Void)?
    var onDrag: ((Bool) -> Void)?
    var makeMenu: (() -> NSMenu)?
    private var grab = NSPoint.zero
    private var startOrigin = NSPoint.zero
    private var dragging = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }

    override func mouseDown(with event: NSEvent) {
        grab = NSEvent.mouseLocation
        startOrigin = window?.frame.origin ?? .zero
        dragging = false
    }
    override func mouseDragged(with event: NSEvent) {
        let p = NSEvent.mouseLocation
        let dx = p.x - grab.x, dy = p.y - grab.y
        if !dragging, hypot(dx, dy) > 4 { dragging = true; onDrag?(true) }
        if dragging { window?.setFrameOrigin(NSPoint(x: startOrigin.x + dx, y: startOrigin.y + dy)) }
    }
    override func mouseUp(with event: NSEvent) {
        if dragging { dragging = false; onDrag?(false) } else { onClick?() }
    }
    override func rightMouseDown(with event: NSEvent) {
        if let menu = makeMenu?() { NSMenu.popUpContextMenu(menu, with: event, for: self) }
    }
}
