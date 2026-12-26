import AppKit

enum Placement {
    // Align each axis independently so dragging into a corner engages both edges.
    static func fit(_ frame: NSRect, in visible: NSRect, snap: Bool = false) -> NSRect {
        func axis(_ value: CGFloat, from lower: CGFloat, to upper: CGFloat) -> CGFloat {
            let position = min(max(lower, value), upper)
            guard snap, upper - lower >= 60 else { return position }
            if position - lower <= 30 { return lower + 16 }
            if upper - position <= 30 { return upper - 16 }
            return position
        }

        let width = min(visible.width, frame.width)
        let height = min(visible.height, frame.height)
        return NSRect(x: axis(frame.minX, from: visible.minX, to: visible.maxX - width),
                      y: axis(frame.minY, from: visible.minY, to: visible.maxY - height),
                      width: width, height: height)
    }
}

final class NoteWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    // Keyboard focus is independent of stacking. Only an explicit menu-bar
    // reveal may lift an unpinned note above the desktop temporarily.
    private static let desktop = NSWindow.Level(rawValue: NSWindow.Level.normal.rawValue - 1)
    var pinned = false {
        didSet { endReveal() }
    }

    func configureDesktop() {
        // A transient window disappears for Mission Control and returns on exit.
        collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        animationBehavior = .none
        endReveal()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(endReveal),
            name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    }

    func reveal() {
        if !pinned { level = .normal }
        makeKeyAndOrderFront(nil)
    }

    @objc func endReveal() {
        let target: NSWindow.Level = pinned ? .floating : Self.desktop
        if level != target { level = target }
    }

    override func resignKey() {
        super.resignKey()
        endReveal()
    }

    var contextMenuProvider: (() -> NSMenu?)?

    func focusEditor() {
        guard let note = contentView as? NoteView else { return }
        if !NSApp.isActive { NSApp.activate(ignoringOtherApps: true) }
        if !isKeyWindow { makeKey() }
        if firstResponder !== note.editor { makeFirstResponder(note.editor) }
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown || event.type == .rightMouseDown { focusEditor() }
        if event.type == .rightMouseDown ||
            (event.type == .leftMouseDown && event.modifierFlags.contains(.control)),
           let menu = contextMenuProvider?(), let contentView {
            NSMenu.popUpContextMenu(menu, with: event, for: contentView)
            return
        }
        super.sendEvent(event)
    }

    func moveNote(grabOffset: NSPoint, event: NSEvent) {
        // Measure from the original grab point so leaving a snap stays smooth.
        let point = convertPoint(toScreen: event.locationInWindow)
        guard let display = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? screen else { return }
        let proposed = NSRect(origin: NSPoint(x: point.x - grabOffset.x, y: point.y - grabOffset.y),
                              size: frame.size)
        let target = Placement.fit(proposed, in: display.visibleFrame, snap: !event.modifierFlags.contains(.option))
        endReveal()
        if target != frame { setFrame(target, display: true) }
    }
}
