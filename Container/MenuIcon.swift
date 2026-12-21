import AppKit

extension NSImage {
    static func quietIcon() -> NSImage {
        let glyph = "☭" as NSString
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 19, weight: .bold),
                                                         .foregroundColor: NSColor.black]
        let size = glyph.size(withAttributes: attributes)
        return NSImage(size: NSSize(width: 22, height: 22), flipped: false) { rect in
            glyph.draw(at: NSPoint(x: (rect.width - size.width) / 2 - 2, y: (rect.height - size.height) / 2 + 1),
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
        switch self {
        case .stopped: return .systemGray
        case .working: return .systemBlue
        case .agent: return .systemYellow
        case .tunnel: return .systemGreen
        case .error: return .systemRed
        }
    }
}

final class StatusBadge: NSView {
    var indicator = AxisIndicator.working {
        didSet { if indicator != oldValue { needsDisplay = true } }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        let circle = NSBezierPath(ovalIn: bounds.insetBy(dx: 0.5, dy: 0.5))
        indicator.color.setFill()
        circle.fill()
        NSColor.black.withAlphaComponent(0.8).setStroke()
        circle.lineWidth = 1
        circle.stroke()

        let mark = NSBezierPath()
        mark.lineCapStyle = .round
        mark.lineJoinStyle = .round
        mark.lineWidth = 1.5
        NSColor.black.setStroke()
        switch indicator {
        case .stopped:
            mark.appendOval(in: bounds.insetBy(dx: 3, dy: 3))
        case .working:
            mark.move(to: NSPoint(x: 5, y: 7.5))
            mark.line(to: NSPoint(x: 5, y: 5))
            mark.line(to: NSPoint(x: 7, y: 4))
        case .agent:
            mark.move(to: NSPoint(x: 3, y: 5))
            mark.line(to: NSPoint(x: 7, y: 5))
        case .tunnel:
            mark.move(to: NSPoint(x: 2.6, y: 5))
            mark.line(to: NSPoint(x: 4.3, y: 3.3))
            mark.line(to: NSPoint(x: 7.5, y: 6.8))
        case .error:
            mark.move(to: NSPoint(x: 5, y: 7.5))
            mark.line(to: NSPoint(x: 5, y: 4.7))
            mark.move(to: NSPoint(x: 5, y: 2.6))
            mark.line(to: NSPoint(x: 5, y: 2.7))
        }
        mark.stroke()
    }
}
