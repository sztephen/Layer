import AppKit

/// Hide the card at the beginning of Mission Control. AppKit's .transient
/// behavior remains the fallback on systems with a different overview layout.
@MainActor
final class Overview {
    private weak var window: NoteWindow?
    private var timer: Timer?
    private var previous: CFArray?
    private var suppressed = false
    private var sleeping = false

    init(window: NoteWindow) {
        self.window = window
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(sleep), name: NSWorkspace.screensDidSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(wake), name: NSWorkspace.screensDidWakeNotification, object: nil)
        refresh()
    }

    @objc private func sleep() { sleeping = true; refresh() }
    @objc private func wake() { sleeping = false; refresh() }

    func refresh() {
        guard let window, !sleeping, window.isVisible,
              suppressed || window.occlusionState.contains(.visible) else {
            timer?.invalidate()
            timer = nil
            previous = nil
            return
        }
        guard timer == nil else { return }
        schedule()
        check()
    }

    private func schedule() {
        timer?.invalidate()
        let timer = Timer(timeInterval: suppressed ? 0.08 : 0.032, target: self,
                          selector: #selector(check), userInfo: nil, repeats: true)
        timer.tolerance = 0.004
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    @objc private func check() {
        guard let window, let ids = LayerCopyWindows() else { return }
        if let previous, CFEqual(ids, previous) { return }
        previous = ids
        guard let rows = CGWindowListCreateDescriptionFromArray(ids) as? [NSDictionary] else { return }
        let active = rows.contains { info in
            guard let layer = info[kCGWindowLayer] as? Int, layer == 19,
                  let pid = info[kCGWindowOwnerPID] as? pid_t,
                  let rect = info[kCGWindowBounds] as? NSDictionary,
                  let width = rect["Width"] as? CGFloat, width > 400,
                  let height = rect["Height"] as? CGFloat, height > 300 else { return false }
            return NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == "com.apple.WindowManager"
        }
        guard suppressed != active else { return }
        suppressed = active
        if active { window.endReveal() }
        // Never order the window front when leaving Mission Control.
        window.alphaValue = active ? 0 : 1
        schedule()
        refresh()
    }
}
