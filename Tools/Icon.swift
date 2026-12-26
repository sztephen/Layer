import AppKit

@main struct Icon {
    static func main() throws {
        for points in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let size = points * scale
                let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
                let t = NSAffineTransform()
                t.scale(by: CGFloat(size) / 100)
                t.concat()
                let base = NSBezierPath(roundedRect: NSRect(x: 9, y: 9, width: 82, height: 82),
                                        xRadius: 19, yRadius: 19)
                NSGraphicsContext.saveGraphicsState()
                let shadow = NSShadow()
                shadow.shadowColor = Mark.color(0x0d0b28, 0.35)
                shadow.shadowBlurRadius = 3
                shadow.shadowOffset = NSSize(width: 0, height: -2)
                shadow.set()
                Mark.color(0xe9edf5).setFill()
                base.fill()
                NSGraphicsContext.restoreGraphicsState()
                NSGradient(colors: [Mark.color(0xffffff), Mark.color(0xf8faff), Mark.color(0xedf0f9),
                                    Mark.color(0xd4d9ea)])!.draw(in: base, angle: -55)
                Mark.color(0xffffff, 0.38).setStroke()
                base.lineWidth = 0.65
                base.stroke()
                Mark.draw(in: NSRect(x: 19, y: 19, width: 62, height: 62), icon: true)
                NSGraphicsContext.restoreGraphicsState()
                let suffix = scale == 1 ? "" : "@2x"
                let path = ".build/Layer.iconset/icon_\(points)x\(points)\(suffix).png"
                try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
            }
        }
    }
}
