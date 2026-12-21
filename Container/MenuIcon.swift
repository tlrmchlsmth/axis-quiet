import AppKit

extension NSImage {
    static func quietIcon() -> NSImage {
        let glyph = "☭" as NSString
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 19, weight: .bold),
                                                         .foregroundColor: NSColor.black]
        let size = glyph.size(withAttributes: attributes)
        return NSImage(size: NSSize(width: 22, height: 22), flipped: false) { rect in
            glyph.draw(at: NSPoint(x: (rect.width - size.width) / 2 - 1, y: (rect.height - size.height) / 2 + 1),
                       withAttributes: attributes)
            return true
        }
    }
}

// Keep the status button's template glyph so macOS still handles light,
// dark and selected appearances. Only the corner badge uses fixed colors.
enum AxisIndicator {
    case stopped, working, agent, tunnel, error

    init(_ state: String) {
        switch state {
        case "Stopped": self = .stopped
        case "Checking…", "Starting…", "Stopping…": self = .working
        case "Agent running": self = .agent
        case "Tunnel present": self = .tunnel
        default: self = .error
        }
    }

    var color: NSColor {
        // Neutral accents and gray from morhetz/gruvbox.
        let rgb: Int
        switch self {
        case .stopped: rgb = 0x928374
        case .working, .agent: rgb = 0xd79921
        case .tunnel: rgb = 0x98971a
        case .error: rgb = 0xcc241d
        }
        return NSColor(srgbRed: CGFloat(rgb >> 16) / 255,
                       green: CGFloat((rgb >> 8) & 255) / 255,
                       blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
}

final class StatusBadge: NSView {
    var indicator = AxisIndicator.working {
        didSet { if indicator != oldValue { needsDisplay = true } }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        indicator.color.setFill()
        // Rotate the same 8 × 7 point arrow about the badge center.
        let transform = NSAffineTransform()
        transform.translateX(by: bounds.midX, yBy: bounds.midY)
        switch indicator {
        case .tunnel: break
        case .working, .agent: transform.rotate(byDegrees: -90)
        case .stopped, .error: transform.rotate(byDegrees: 180)
        }
        let arrow = NSBezierPath()
        arrow.move(to: NSPoint(x: -4, y: -1))
        arrow.line(to: NSPoint(x: 0, y: 3))
        arrow.line(to: NSPoint(x: 4, y: -1))
        arrow.line(to: NSPoint(x: 1, y: -1))
        arrow.line(to: NSPoint(x: 1, y: -4))
        arrow.line(to: NSPoint(x: -1, y: -4))
        arrow.line(to: NSPoint(x: -1, y: -1))
        arrow.close()
        transform.transform(arrow).fill()
    }
}
