import AppKit

/// A template version of the blue Control keycap, with a transparent chevron.
enum MenuLogo: CaseIterable {
    case active, paused, bypass, unavailable, cut

    var image: NSImage {
        if self == .cut, let scissors = NSImage(systemSymbolName:"scissors",accessibilityDescription:"Finder cut pending") {
            scissors.isTemplate = true
            return scissors
        }
        let image = NSImage(size:NSSize(width:20,height:18),flipped:false) { _ in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.saveGState()
            defer { c.restoreGState() }
            c.setFillColor(NSColor.black.cgColor)
            c.setStrokeColor(NSColor.black.cgColor)
            c.setLineCap(.round)
            c.setLineJoin(.round)
            let key = CGPath(roundedRect:CGRect(x:2,y:1,width:16,height:16),
                             cornerWidth:4,cornerHeight:4,transform:nil)
            c.addPath(key)
            if self == .bypass {
                c.setLineWidth(1.5)
                c.strokePath()
            } else {
                c.fillPath()
                c.setBlendMode(.clear)
            }
            // At menu-bar size, use the full key face instead of overlapping badges.
            switch self {
            case .active, .bypass, .cut:
                c.setLineWidth(1.9)
                c.move(to:CGPoint(x:6,y:7.5))
                c.addLine(to:CGPoint(x:10,y:11.5))
                c.addLine(to:CGPoint(x:14,y:7.5))
                c.strokePath()
            case .paused:
                c.fill(CGRect(x:7,y:5,width:2,height:8))
                c.fill(CGRect(x:11,y:5,width:2,height:8))
            case .unavailable:
                c.fill(CGRect(x:9,y:8,width:2,height:6))
                c.fillEllipse(in:CGRect(x:8.75,y:4,width:2.5,height:2.5))
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
