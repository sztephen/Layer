import AppKit

@MainActor
func testPlacement() {
    let visible = NSRect(x: -1440, y: 72, width: 1440, height: 800)
    let note = NSRect(x: -1100, y: 300, width: 348, height: 264)
    func snap(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
        let frame = NSRect(origin: NSPoint(x: x, y: y), size: note.size)
        let result = Placement.fit(frame, in: visible, snap: true)
        precondition(visible.contains(result) && result.size == note.size)
        return result.origin
    }
    for (x, targetX): (CGFloat, CGFloat) in [(-1500, -1424), (-1410, -1424), (-1100, -1100), (-365, -364), (-100, -364)] {
        for (y, targetY): (CGFloat, CGFloat) in [(0, 88), (94, 88), (300, 300), (588, 592), (900, 592)] {
            precondition(snap(x, y) == NSPoint(x: targetX, y: targetY))
        }
    }
    let free = NSRect(x: -1433, y: 74, width: 348, height: 264)
    precondition(Placement.fit(free, in: visible) == free)
    precondition(Placement.fit(visible, in: note, snap: true) == note)
    print("Passed snapping, free placement, off-screen and secondary-display tests")

    let window = NoteWindow(contentRect: NSRect(origin: .zero, size: note.size),
                            styleMask: [.borderless, .resizable], backing: .buffered, defer: false)
    window.alphaValue = 0
    window.configureDesktop()
    let view = NoteView(frame: window.frame)
    window.contentView = view
    view.layoutSubtreeIfNeeded()
    precondition(window.collectionBehavior.contains([.canJoinAllSpaces, .transient]))
    precondition(!window.collectionBehavior.contains(.stationary))
    precondition(view.scroll.frame.minY == 16)
    let desktop = window.level
    precondition(desktop.rawValue < NSWindow.Level.normal.rawValue)
    window.makeKeyAndOrderFront(nil)
    precondition(window.makeFirstResponder(view.editor))
    view.editor.insertText("Typing", replacementRange: NSRange(location: 0, length: 0))
    func hit(_ x: CGFloat, _ y: CGFloat) -> NSView? {
        view.hitTest(view.convert(NSPoint(x: x, y: y), to: view.superview))
    }
    precondition(hit(30, 26) === view.editor)
    precondition(hit(34, 150) === view)
    precondition(hit(150, 10) === view)
    precondition(hit(12, 25) === view)
    let editor = view.editor
    precondition(editor.handleEdit("a", modifiers: .command))
    precondition(editor.selectedRange() == NSRange(location: 0, length: 6))
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    board.clearContents()
    precondition(editor.writeSelection(to: board, types: editor.writablePasteboardTypes))
    editor.deleteBackward(nil)
    precondition(editor.string.isEmpty && board.string(forType: .string) == "Typing")
    precondition(editor.readSelection(from: board))
    precondition(editor.string == "Typing")
    precondition(!editor.handleEdit("a", modifiers: [.command, .control]))
    print("Passed Select All and private pasteboard copy, delete and paste tests")
    window.setFrameOrigin(NSPoint(x: 100, y: 200))
    precondition(window.level == desktop)
    func changeSpace() {
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    }
    changeSpace()
    precondition(window.level == desktop && view.editor.string == "Typing")
    window.reveal()
    precondition(window.level == .normal)
    changeSpace()
    precondition(window.level == desktop)
    window.pinned = true
    changeSpace()
    precondition(window.level == .floating)
    window.pinned = false
    precondition(window.level == desktop)
    window.orderOut(nil)
    print("Passed focus, movement, typing, menu reveal, pinning and Space notification tests")
}
