import AppKit

@main
struct LayerTests {
    @MainActor
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = NoteStore(file: root.appendingPathComponent("Layer/Note.txt"))
        let missing = try store.read()
        precondition(missing.isEmpty)
        for text in ["First\nSecond\n", "日本語 🫧\n\nCafé", String(repeating: "test\n", count: 5000), ""] {
            try store.write(text)
            let loaded = try NoteStore(file: store.file).read()
            precondition(loaded == text)
        }
        try Data([0xff]).write(to: store.file)
        do {
            _ = try store.read()
            fatalError("Unreadable content must not be mistaken for a missing note")
        } catch {}
        print("Passed note creation, save, reopen, deletion and invalid UTF-8 tests")

        _ = NSApplication.shared
        testPlacement()
        let view = NoteView(frame: NSRect(x: 0, y: 0, width: 348, height: 264))
        view.layoutSubtreeIfNeeded()
        precondition(view.maskImage != nil)
        let editor = view.editor
        editor.string = String(repeating: "Some words that will wrap across many lines. ", count: 20)
        func textHeight(_ width: CGFloat) -> CGFloat {
            view.setFrameSize(NSSize(width: width, height: 245))
            view.layoutSubtreeIfNeeded()
            let manager = editor.layoutManager!
            manager.ensureLayout(for: editor.textContainer!)
            precondition(abs(editor.frame.width - view.scroll.contentSize.width) < 1)
            precondition(abs(editor.textContainer!.containerSize.width - editor.frame.width + 30) < 1)
            return manager.usedRect(for: editor.textContainer!).height
        }
        let narrow = textHeight(242)
        let wide = textHeight(560)
        precondition(narrow > wide && wide > view.scroll.contentSize.height)
        editor.string = ""
        editor.sizeToFit()
        precondition(editor.frame.height == view.scroll.contentSize.height)
        print("Passed mask, resize, text wrapping, scrolling and clearing tests")
    }
}
