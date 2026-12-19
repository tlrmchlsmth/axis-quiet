import AppKit

extension NSImage {
    static func quietIcon() -> NSImage {
        return NSImage(size: NSSize(width: 19, height: 19), flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.saveGState()
            defer { context.restoreGState() }
            context.translateBy(x: rect.midX, y: rect.midY)
            // Draw in menu bar points so the hammer clears the diagonal.
            context.move(to: CGPoint(x: -2.6, y: 5.6))
            context.addCurve(to: CGPoint(x: -4, y: -3.4),
                             control1: CGPoint(x: 5.4, y: 5),
                             control2: CGPoint(x: 5.2, y: -7))
            context.addCurve(to: CGPoint(x: -2.6, y: 5.6),
                             control1: CGPoint(x: 4, y: -10.5),
                             control2: CGPoint(x: 10.8, y: 5.5))
            context.fillPath()
            context.setLineWidth(1.8)
            context.strokeLineSegments(between: [CGPoint(x: -3.5, y: -2.9), CGPoint(x: -5, y: -4.2)])
            context.setLineWidth(1.45)
            context.strokeLineSegments(between: [CGPoint(x: -2.6, y: 2.3), CGPoint(x: 4, y: -4.3)])
            context.setLineWidth(2.1)
            context.strokeLineSegments(between: [CGPoint(x: -4.5, y: 0.4), CGPoint(x: -0.7, y: 4.2)])

            // Clear a narrow gap on both sides of the slash for either menu bar theme.
            let slash = [CGPoint(x: -5, y: -6.9), CGPoint(x: 5, y: 6.9)]
            context.setBlendMode(.clear)
            context.setLineWidth(2.4)
            context.strokeLineSegments(between: slash)
            context.setBlendMode(.normal)
            context.setLineWidth(1.5)
            context.strokeLineSegments(between: slash)
            context.strokeEllipse(in: CGRect(x: -8.5, y: -8.5, width: 17, height: 17))
            return true
        }
    }
}
