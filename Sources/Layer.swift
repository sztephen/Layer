import AppKit
import ServiceManagement

#if !TESTING
@main
struct Layer {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
#endif

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSTextViewDelegate {
    private let defaults = UserDefaults.standard
    private let login = SMAppService.mainApp
    private var statusItem: NSStatusItem!
    private var store: NoteStore!
    private var dirty = false
    private var retry: Timer?
    private var window: NoteWindow!
    private var note: NoteView!
    private var overview: Overview?

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            store = try NoteStore.local()
            let text = try store.read()
            prepareWindow(text: text)
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "Couldn’t open your note"
            alert.informativeText = error.localizedDescription + " Your saved file has been left untouched."
            alert.runModal()
            NSApp.terminate(nil)
            return
        }
        installMenu()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = Mark.image(size: 19, template: true)
        statusItem.button?.toolTip = "Show Layer • Right-click for options"
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusClick)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(save),
            name: NSWorkspace.willSleepNotification, object: nil)
        if !defaults.bool(forKey: "configuredLoginAtInstall"),
           Bundle.main.bundleURL.deletingLastPathComponent().lastPathComponent == "Applications" {
            if login.status == .notRegistered || login.status == .notFound { setLogin(true) }
            defaults.set(true, forKey: "configuredLoginAtInstall")
        }
        window.orderFrontRegardless()
        if #available(macOS 27, *) { overview = Overview(window: window) }
    }

    private func prepareWindow(text: String) {
        let screen = NSScreen.main!.visibleFrame
        let initial = NSRect(x: screen.maxX - 380, y: screen.maxY - 304, width: 348, height: 264)
        window = NoteWindow(contentRect: initial, styleMask: [.borderless, .resizable],
                            backing: .buffered, defer: false)
        window.minSize = NSSize(width: 242, height: 148)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.title = "Layer"
        window.isReleasedWhenClosed = false
        window.configureDesktop()
        if let frame = defaults.string(forKey: "frame") {
            let rect = NSRectFromString(frame)
            if rect.width >= window.minSize.width && rect.height >= window.minSize.height {
                window.setFrame(rect, display: false)
                fitToScreen()
            }
        }
        note = NoteView(frame: NSRect(origin: .zero, size: window.frame.size))
        window.contentView = note
        note.layoutSubtreeIfNeeded()
        note.editor.string = text
        note.editor.setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
        note.editor.scrollRangeToVisible(note.editor.selectedRange())
        note.editor.delegate = self
        window.initialFirstResponder = note.editor
        window.delegate = self
        window.contextMenuProvider = { [weak self] in self?.options(includeEditing: true) }
        window.pinned = defaults.bool(forKey: "pinned")
    }

    private func fitToScreen() {
        let frame = window.frame
        let screens = NSScreen.screens
        guard let screen = screens.max(by: {
            frame.intersection($0.visibleFrame).area < frame.intersection($1.visibleFrame).area
        }) else { return }
        let target = Placement.fit(frame, in: screen.visibleFrame)
        if frame != target { window.setFrame(target, display: true) }
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        if window != nil { fitToScreen() }
    }
    func windowDidChangeOcclusionState(_ notification: Notification) { overview?.refresh() }
    func windowDidMove(_ notification: Notification) { rememberFrame() }
    func windowDidEndLiveResize(_ notification: Notification) { rememberFrame() }
    func applicationDidResignActive(_ notification: Notification) { window?.endReveal() }

    private func rememberFrame() {
        defaults.set(NSStringFromRect(window.frame), forKey: "frame")
    }

    @objc private func togglePin() {
        window.pinned.toggle()
        defaults.set(window.pinned, forKey: "pinned")
    }

    @objc private func showNote() {
        NSApp.activate(ignoringOtherApps: true)
        window.reveal()
        overview?.refresh()
        window.makeFirstResponder(note.editor)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showNote()
        return true
    }

    func textDidChange(_ notification: Notification) {
        dirty = true
        save()
    }

    @objc private func save() {
        guard dirty else { return }
        do {
            try store.write(note.editor.string)
            dirty = false
            retry?.invalidate()
            retry = nil
            if !note.warning.isHidden {
                note.warning.isHidden = true
                note.needsLayout = true
            }
        } catch {
            note.warning.isHidden = false
            note.warning.toolTip = error.localizedDescription
            note.needsLayout = true
            if retry == nil {
                retry = Timer.scheduledTimer(timeInterval: 3, target: self, selector: #selector(save),
                                             userInfo: nil, repeats: true)
            }
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        save()
        guard dirty else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = "Your last changes couldn’t be saved."
        alert.informativeText = "Keep Layer open to retry, or copy the text somewhere safe before quitting."
        alert.addButton(withTitle: "Keep Open")
        alert.addButton(withTitle: "Quit Without Saving")
        return alert.runModal() == .alertFirstButtonReturn ? .terminateCancel : .terminateNow
    }

    private func installMenu() {
        let bar = NSMenu()
        let appMenu = NSMenu(title: "Layer")
        appMenu.addItem(withTitle: "Hide Note", action: #selector(hideNote), keyEquivalent: "w").target = self
        appMenu.addItem(withTitle: "Quit Layer", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        bar.addItem(withTitle: "Layer", action: nil, keyEquivalent: "").submenu = appMenu
        let edit = NSMenu(title: "Edit")
        for (name, selector, key) in [
            ("Undo", "undo:", "z"), ("Redo", "redo:", "Z"),
            ("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
            ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a")
        ] {
            edit.addItem(withTitle: name, action: NSSelectorFromString(selector), keyEquivalent: key)
        }
        let find: [(String, String, NSTextFinder.Action)] = [
            ("Find…", "f", .showFindInterface), ("Find Next", "g", .nextMatch),
            ("Find Previous", "G", .previousMatch), ("Use Selection for Find", "e", .setSearchString)
        ]
        for (name, key, action) in find {
            let item = edit.addItem(withTitle: name, action: #selector(NSTextView.performFindPanelAction(_:)), keyEquivalent: key)
            item.tag = action.rawValue
        }
        bar.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
        NSApp.mainMenu = bar
    }

    @objc private func statusClick() {
        if NSApp.currentEvent?.type == .rightMouseUp || NSApp.currentEvent?.modifierFlags.contains(.control) == true {
            if let button = statusItem.button {
                options().popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 4), in: button)
            }
        } else {
            showNote()
        }
    }

    private func options(includeEditing: Bool = false) -> NSMenu {
        let menu = NSMenu()
        func item(_ title: String, _ action: Selector, _ key: String = "") -> NSMenuItem {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
            item.target = self
            return item
        }
        item("Keep on Top", #selector(togglePin)).state = window.pinned ? .on : .off
        let approval = login.status == .requiresApproval
        item(approval ? "Approve Login in Settings…" : "Open at Login", #selector(toggleLogin)).state =
            login.status == .enabled ? .on : .off
        if includeEditing {
            menu.addItem(.separator())
            for (name, action, key) in [("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
                                        ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a")] {
                menu.addItem(withTitle: name, action: NSSelectorFromString(action), keyEquivalent: key).target = note.editor
            }
        }
        menu.addItem(.separator())
        if window.isVisible {
            _ = item("Hide Note", #selector(hideNote), "w")
        } else {
            _ = item("Show Note", #selector(showNote))
        }
        _ = item("Quit Layer", #selector(quit), "q")
        return menu
    }

    @objc private func hideNote() { window.orderOut(nil); overview?.refresh() }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func toggleLogin() {
        if login.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        } else {
            setLogin(login.status != .enabled)
        }
    }

    private func setLogin(_ enabled: Bool) {
        do {
            if enabled { try login.register() } else { try login.unregister() }
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "Couldn’t change Open at Login"
            alert.runModal()
        }
    }
}

private extension NSRect {
    var area: CGFloat { isNull ? 0 : width * height }
}
