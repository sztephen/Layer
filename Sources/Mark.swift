import AppKit

enum Mark {
    static func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }

    // A pair of rounded sheets, in a 100-point square.
    static func draw(in rect: NSRect, icon: Bool = false, template: Bool = false) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let t = NSAffineTransform()
        t.translateX(by: rect.minX, yBy: rect.minY)
        t.scaleX(by: rect.width / 100, yBy: rect.height / 100)
        t.concat()

        func layer(at y: CGFloat) -> NSBezierPath {
            let path = NSBezierPath()
            path.move(to: NSPoint(x: 42, y: y+24))
            path.curve(to: NSPoint(x: 58, y: y+24), controlPoint1: NSPoint(x: 47, y: y+27),
                       controlPoint2: NSPoint(x: 53, y: y+27))
            path.line(to: NSPoint(x: 93, y: y+4.5))
            path.curve(to: NSPoint(x: 93, y: y-4.5), controlPoint1: NSPoint(x: 98, y: y+1.8),
                       controlPoint2: NSPoint(x: 98, y: y-1.8))
            path.line(to: NSPoint(x: 58, y: y-24))
            path.curve(to: NSPoint(x: 42, y: y-24), controlPoint1: NSPoint(x: 53, y: y-27),
                       controlPoint2: NSPoint(x: 47, y: y-27))
            path.line(to: NSPoint(x: 7, y: y-4.5))
            path.curve(to: NSPoint(x: 7, y: y+4.5), controlPoint1: NSPoint(x: 2, y: y-1.8),
                       controlPoint2: NSPoint(x: 2, y: y+1.8))
            path.close()
            return path
        }
        let bottom = layer(at: 36), top = layer(at: 64)
        if template {
            NSColor.black.setFill()
            top.fill()
            let edge = NSBezierPath()
            edge.move(to: NSPoint(x: 8, y: 36))
            edge.line(to: NSPoint(x: 43, y: 16))
            edge.curve(to: NSPoint(x: 57, y: 16), controlPoint1: NSPoint(x: 48, y: 13),
                       controlPoint2: NSPoint(x: 52, y: 13))
            edge.line(to: NSPoint(x: 92, y: 36))
            edge.lineCapStyle = .round
            edge.lineWidth = 9
            NSColor.black.setStroke()
            edge.stroke()
            return
        }
        func shadow(_ shape: NSBezierPath, opacity: CGFloat) {
            guard icon else { return }
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = color(0x212285, opacity)
            shadow.shadowBlurRadius = 5
            shadow.shadowOffset = NSSize(width: 0, height: -3)
            shadow.set()
            color(0x645dff, 0.65).setFill()
            shape.fill()
            NSGraphicsContext.restoreGraphicsState()
        }
        shadow(bottom, opacity: 0.35)
        NSGradient(colors: [color(0x73caff), color(0x5464fa), color(0x7045ee)])!.draw(in: bottom, angle: -35)
        shadow(top, opacity: 0.48)
        NSGradient(colors: [color(0xc6f3ff), color(0x80c9ff, 0.9), color(0x9690ff, 0.6)])!.draw(in: top, angle: -58)
        color(0xffffff, 0.8).setStroke()
        top.lineWidth = icon ? 0.85 : 2.8
        top.stroke()
    }

    static func image(size: CGFloat, template: Bool = false) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            draw(in: rect, template: template)
            return true
        }
        image.isTemplate = template
        return image
    }
}
