import AppKit

final class Editor: NSTextView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // A menu-bar app may have no active Edit menu while the desktop has focus.
    // Handle standard editing keys here and leave navigation and IME input to AppKit.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let key = event.charactersIgnoringModifiers?.lowercased()
        guard let key, window?.firstResponder === self, flags.contains(.command) else {
            return super.performKeyEquivalent(with: event)
        }
        return handleEdit(key, modifiers: flags) || super.performKeyEquivalent(with: event)
    }

    func handleEdit(_ key: String, modifiers: NSEvent.ModifierFlags) -> Bool {
        switch (modifiers, key) {
        case (.command, "a"): selectAll(nil)
        case (.command, "c"): copy(nil)
        case (.command, "x"): cut(nil)
        case (.command, "v"), ([.command, .shift, .option], "v"): pasteAsPlainText(nil)
        case (.command, "z"): undoManager?.undo()
        case ([.command, .shift], "z"): undoManager?.redo()
        default: return false
        }
        return true
    }

    override func draw(_ rect: NSRect) {
        super.draw(rect)
        if string.isEmpty {
            let origin = textContainerOrigin
            ("Start typing…" as NSString).draw(at: origin, withAttributes: [
                .font: font ?? NSFont.systemFont(ofSize: 16),
                .foregroundColor: NSColor.labelColor.withAlphaComponent(0.46)
            ])
        }
    }

    override func didChangeText() {
        super.didChangeText()
        needsDisplay = true
    }
}

// Keep the backdrop active when the user switches to another app.
final class NoteView: NSVisualEffectView {
    let editor = Editor(frame: .zero)
    let scroll = NSScrollView()
    let warning = NSTextField(labelWithString: "Couldn’t save · Retrying…")
    private var grabOffset: NSPoint?
    private var moved = false
    private let tint = CAGradientLayer()
    private let rim = CAGradientLayer()
    private let outline = CAShapeLayer()
    private let radius: CGFloat = 23
    override var isFlipped: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        material = .hudWindow
        blendingMode = .behindWindow
        state = .active
        wantsLayer = true
        // Behind-window blur is composited outside the view's layer tree.
        // Mask the material itself and give the tint and rim the same circular arc.
        let side = radius * 2 + 2
        let r = radius
        let mask = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r).fill()
            return true
        }
        mask.capInsets = NSEdgeInsets(top: r, left: r, bottom: r, right: r)
        mask.resizingMode = .stretch
        maskImage = mask
        tint.cornerRadius = radius
        tint.masksToBounds = true
        tint.startPoint = CGPoint(x: 0.12, y: 0)
        tint.endPoint = CGPoint(x: 0.78, y: 1)
        layer?.addSublayer(tint)
        rim.startPoint = CGPoint(x: 0.25, y: 0)
        rim.endPoint = CGPoint(x: 0.7, y: 1)
        outline.fillColor = nil
        outline.lineWidth = 1
        outline.strokeColor = NSColor.white.cgColor
        rim.mask = outline
        layer?.addSublayer(rim)
        updateGlass()

        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.scrollerStyle = .overlay
        scroll.autohidesScrollers = true
        addSubview(scroll)

        editor.drawsBackground = false
        editor.isRichText = false
        editor.importsGraphics = false
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isAutomaticLinkDetectionEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.allowsUndo = true
        editor.usesFindPanel = true
        editor.usesFindBar = false
        editor.isHorizontallyResizable = false
        editor.isVerticallyResizable = true
        editor.autoresizingMask = [.width]
        editor.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        editor.textContainer?.widthTracksTextView = true
        editor.textContainer?.containerSize = NSSize(width: frame.width - 40, height: CGFloat.greatestFiniteMagnitude)
        editor.textContainer?.lineFragmentPadding = 0
        editor.textContainerInset = NSSize(width: 15, height: 2)
        editor.font = NSFont.systemFont(ofSize: 16, weight: .regular)
        editor.textColor = .labelColor
        editor.insertionPointColor = .labelColor
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 5
        editor.defaultParagraphStyle = style
        editor.typingAttributes[.paragraphStyle] = style
        editor.setAccessibilityLabel("Note")
        scroll.documentView = editor

        warning.isHidden = true
        warning.font = .systemFont(ofSize: 12, weight: .medium)
        warning.textColor = .systemOrange
        addSubview(warning)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let hit = super.hitTest(point) else { return nil }
        if hit === self || hit === warning { return self }
        // Let native text selection and scrollbar tracking keep their events.
        guard hit === editor else { return hit }
        let local = editor.convert(point, from: superview)
        if local.x < 12 || local.x > editor.bounds.width - 12 { return self }
        if editor.bounds.height <= scroll.contentSize.height,
           let layout = editor.layoutManager, let container = editor.textContainer {
            layout.ensureLayout(for: container)
            let bottom = max(layout.usedRect(for: container).maxY, layout.extraLineFragmentRect.maxY)
            if local.y > editor.textContainerOrigin.y + max(22, bottom) + 3 { return self }
        }
        return editor
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(NSRect(x: 6, y: 4, width: bounds.width - 12, height: 12), cursor: .openHand)
        addCursorRect(NSRect(x: 6, y: bounds.height - 16, width: bounds.width - 12, height: 12), cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        grabOffset = event.locationInWindow
        moved = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let grabOffset, let window = window as? NoteWindow else { return }
        let point = event.locationInWindow
        guard moved || hypot(point.x - grabOffset.x, point.y - grabOffset.y) >= 3 else { return }
        moved = true
        window.moveNote(grabOffset: grabOffset, event: event)
    }

    override func mouseUp(with event: NSEvent) {
        defer { grabOffset = nil }
        guard grabOffset != nil, !moved else { return }
        window?.makeFirstResponder(editor)
        let index = editor.characterIndexForInsertion(at: editor.convert(event.locationInWindow, from: nil))
        editor.setSelectedRange(NSRange(location: min(index, editor.string.utf16.count), length: 0))
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateGlass()
    }

    private func updateGlass() {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        material = dark ? .hudWindow : .popover
        let white = { (alpha: CGFloat) in NSColor.white.withAlphaComponent(alpha).cgColor }
        tint.colors = dark
            ? [Mark.color(0xdddfff, 0.12).cgColor, white(0.038), Mark.color(0x9eacff, 0.06).cgColor]
            : [white(0.35), white(0.06), Mark.color(0xcad8ff, 0.16).cgColor]
        rim.colors = dark ? [white(0.42), white(0.12), white(0.21)]
                          : [white(0.95), white(0.40), white(0.72)]
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        tint.frame = bounds
        rim.frame = bounds
        outline.frame = bounds
        outline.path = CGPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), cornerWidth: radius - 0.5,
                              cornerHeight: radius - 0.5, transform: nil)
        CATransaction.commit()

        warning.frame = NSRect(x: 19, y: bounds.height - 30, width: bounds.width - 38, height: 16)
        scroll.frame = NSRect(x: 6, y: 16, width: bounds.width - 12,
                              height: bounds.height - (warning.isHidden ? 32 : 52))
        let size = scroll.contentSize
        editor.minSize = size
        editor.setFrameSize(NSSize(width: size.width, height: max(editor.frame.height, size.height)))
        editor.sizeToFit()
    }
}
