import SwiftUI

// SwiftUI's indicator visibility still lets AppKit reclaim a legacy scroller's
// width. Scope the change to the table covering this background marker.
struct StableScrollGutter: NSViewRepresentable {
    final class Marker: NSView {
        override func hitTest(_ point:NSPoint) -> NSView? { nil }

        func configure() {
            guard let root = window?.contentView, !bounds.isEmpty else { return }
            let center = NSPoint(x:bounds.midX,y:bounds.midY)
            func visit(_ view:NSView) {
                guard !view.isHidden, view.bounds.contains(view.convert(center,from:self)) else { return }
                if let scroll = view as? NSScrollView, scroll.documentView is NSTableView {
                    if scroll.autohidesScrollers { scroll.autohidesScrollers = false }
                    return
                }
                for child in view.subviews { visit(child) }
            }
            visit(root)
        }
    }
    func makeNSView(context:NSViewRepresentableContext<Self>) -> Marker { Marker() }
    func updateNSView(_ marker:Marker,context:NSViewRepresentableContext<Self>) {
        DispatchQueue.main.async { [weak marker] in marker?.configure() }
    }
}
