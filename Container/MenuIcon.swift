import AppKit

extension NSImage {
    static func quietIcon() -> NSImage {
        let glyph = "☭" as NSString
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 19, weight: .bold),
                                                         .foregroundColor: NSColor.black]
        let size = glyph.size(withAttributes: attributes)
        return NSImage(size: NSSize(width: 22, height: 22), flipped: false) { rect in
            glyph.draw(at: NSPoint(x: (rect.width - size.width) / 2, y: (rect.height - size.height) / 2),
                       withAttributes: attributes)
            return true
        }
    }
}
