import SwiftUI

// Render a settings preview in a separate process without starting the monitor.
@main enum Render {
    @MainActor static func main() {
        _ = NSApplication.shared
        let menu = NSMenu()
        let settings = menu.addItem(withTitle:"Settings…",action:#selector(AppDelegate.openSettings),keyEquivalent:",")
        settings.image = NSImage(systemSymbolName:"gearshape",accessibilityDescription:nil)
        let quit = menu.addItem(withTitle:"Quit Cmdless",action:#selector(AppDelegate.quit),keyEquivalent:"q")
        AppDelegate.alignStatusMenu(menu)
        precondition(settings.image == nil && settings.indentationLevel == quit.indentationLevel)
        precondition(settings.keyEquivalent == "," && settings.action == #selector(AppDelegate.openSettings))
        #if compiler(>=6.4)
        if #available(macOS 27.0, *) {
            precondition(settings.preferredImageVisibility == .hidden)
        }
        #endif
        let suite = "cmdless.test." + UUID().uuidString
        let store = UserDefaults(suiteName:suite)!
        defer { store.removePersistentDomain(forName:suite) }
        var future = Settings(onboarded:true)
        future.version = 99
        future.apps["example"] = Profile(mode:.disabled)
        let original = try! JSONEncoder().encode(future)
        store.set(original,forKey:"configuration")
        let recovery = Model(configurationStore:store)
        precondition(recovery.needsRecovery && !recovery.settings.enabled)
        recovery.settings.onboarded = true
        precondition(store.data(forKey:"configuration") == original)
        recovery.replaceUnreadableSettings()
        let reopened = Model(configurationStore:store)
        precondition(!reopened.needsRecovery && reopened.settings.onboarded && !reopened.settings.enabled)
        print("Unreadable settings preserved until explicit replacement")
        print("Text-only status menu and Settings shortcut passed")
        func markerRect(_ node:NSView, in root:NSView) -> NSRect? {
            if node is UpdateButtonMarker.Marker { return node.convert(node.bounds,to:root) }
            for child in node.subviews {
                if let rect = markerRect(child,in:root) { return rect }
            }
            return nil
        }
        var originalRect:NSRect?
        let checkWindow = NSWindow(contentRect:NSRect(x:0,y:0,width:800,height:540),styleMask:.borderless,backing:.buffered,defer:false)
        for (busy,text,available) in [(false,"",false),(true,"",false),(false,"Up to date",false),
            (false,"Available: v1.1.0",true),(false,"Couldn’t check GitHub. Try again later.",false)] {
            let link = available ? URL(string:"https://github.com/cascadingdynamo/Cmdless/releases") : nil
            let host = NSHostingView(rootView:UpdateControl(checking:busy,message:text,release:link,check:{}).frame(width:800,height:540))
            checkWindow.contentView = host
            checkWindow.layoutIfNeeded()
            RunLoop.main.run(until:Date().addingTimeInterval(0.05))
            guard let rect = markerRect(host,in:host) else { fatalError("Missing update control") }
            precondition(rect.width > 0 && (originalRect == nil || originalRect == rect))
            originalRect = rect
        }
        print("Update button bounds stable in all five states",originalRect!)
        let icons = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:MenuLogo.allCases.count*120,pixelsHigh:120,bitsPerSample:8,
            samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:icons)
        NSColor.white.setFill()
        NSRect(x:0,y:0,width:480,height:120).fill()
        for (index,state) in MenuLogo.allCases.enumerated() {
            let image = state.image
            precondition(image.isTemplate)
            image.draw(in:NSRect(x:index*120+10,y:15,width:100,height:90))
        }
        NSGraphicsContext.restoreGraphicsState()
        try! icons.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/menu-icons.png"))
        let model = Model(preview:Settings(onboarded:true))
        model.chooseLayout(.automatic)
        precondition(model.layout.mode == .automatic)
        model.trusted = true
        model.live = true
        model.status = "Active"
        model.sourceApp = Rule.safari
        let iconURL = Bundle.main.url(forResource:"CmdlessKey",withExtension:"png")!
        precondition(NSImage(contentsOf:iconURL)?.isValid == true)
        let view = NSHostingView(rootView:Preferences(model:model))
        let window = NSWindow(contentRect:NSRect(x:0,y:0,width:800,height:592),
                              styleMask:[.titled,.closable],backing:.buffered,defer:false)
        window.contentView = view
        let height = window.frame.height - window.contentLayoutRect.height
        print("Title bar height",height)
        precondition(window.standardWindowButton(.closeButton) != nil && height > 0 && height <= 36)
        func navigation(_ root:NSView) -> NSSegmentedControl? {
            if let control = root as? NSSegmentedControl, control.segmentCount == 4 { return control }
            for child in root.subviews { if let control = navigation(child) { return control } }
            return nil
        }
        let discord = "com.hnc.Discord"
        let running = NSRunningApplication.runningApplications(withBundleIdentifier:discord).contains { $0.activationPolicy == .regular }
        let discovered = AppChoice.discover(saved:[],source:nil).contains { $0.id == discord }
        let savedDiscord = AppChoice.discover(saved:[discord],source:nil).filter { $0.id == discord }
        print("Discord running",running,"discovered",discovered,"saved profile visible",savedDiscord.count == 1)
        precondition((!running || discovered) && savedDiscord.count == 1)
        let sample = AppChoice.discover(saved:["local.test.missing"],source:Rule.safari)
        precondition(sample.filter { $0.id == Rule.safari }.count == 1)
        precondition(sample.contains { $0.id == "local.test.missing" })
        func searchRect(_ root:NSView) -> NSRect? {
            if let field = root as? NSSearchField, field.identifier == SettingsSearch.primaryID {
                return field.convert(field.bounds,to:view)
            }
            return root.subviews.compactMap(searchRect).first
        }
        var shortcutRect:NSRect?
        for pane in Pane.allCases {
            model.section = pane
            for name in [NSAppearance.Name.darkAqua,.aqua] {
                view.appearance = NSAppearance(named:name)
                window.layoutIfNeeded()
                RunLoop.main.run(until:Date().addingTimeInterval(0.12))
                guard let tabs = navigation(view) else { fatalError("Missing settings navigation") }
                precondition(tabs.frame.width >= 350 && tabs.label(forSegment:tabs.selectedSegment) == pane.rawValue)
                if pane == .shortcuts { shortcutRect = searchRect(view) }
                if pane == .applications {
                    guard let bounds = searchRect(view) else { fatalError("Missing application search") }
                    print("Sidebar search", bounds)
                    precondition(bounds == shortcutRect && bounds.maxX <= 210 && bounds.width >= 180)
                }
                let bitmap = view.bitmapImageRepForCachingDisplay(in:view.bounds)!
                view.cacheDisplay(in:view.bounds,to:bitmap)
                let file = "build/\(pane.rawValue)-\(name.rawValue).png"
                try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:file))
            }
        }
        model.section = .applications
        func sidebarRows(_ root:NSView) -> Int? {
            if let table = root as? NSTableView, table.frame.width < 300 { return table.numberOfRows }
            for child in root.subviews { if let count = sidebarRows(child) { return count } }
            return nil
        }
        func rowCount() -> Int {
            window.layoutIfNeeded()
            RunLoop.main.run(until:Date().addingTimeInterval(0.35))
            return sidebarRows(view)!
        }
        func tableBounds(_ root:NSView) -> NSRect? {
            if let table = root as? NSTableView, let scroll = table.enclosingScrollView,
               scroll.frame.width > 360 {
                return scroll.convert(scroll.bounds,to:view)
            }
            return root.subviews.compactMap(tableBounds).first
        }
        _ = rowCount()
        let inherited = tableBounds(view)!
        model.settings.apps[Rule.safari] = Profile(mode:.custom)
        _ = rowCount()
        let custom = tableBounds(view)!
        print("Inherited and custom table bounds",inherited,custom)
        precondition(inherited == custom)
        model.settings.restoreProfile(Rule.safari)
        let before = rowCount()
        precondition(tableBounds(view) == inherited)
        let fakeID = discovered ? "local.test.Discord" : discord
        model.toggleApp(fakeID,game:false)
        let after = rowCount()
        print("Application sidebar rows before and after adding profile",before,after)
        precondition(after > before && model.settings.apps[fakeID]?.mode == .disabled)
        model.toggleApp(fakeID,game:false)
        precondition(rowCount() == after && model.settings.apps[fakeID]?.mode == .inherit)
        model.settings.restoreProfile(fakeID)
        precondition(rowCount() == before)
        func descendants<T:NSView>(_ root:NSView,_ type:T.Type) -> [T] {
            root.subviews.flatMap { child -> [T] in
                if let match = child as? T { return [match] }
                return descendants(child,type)
            }
        }
        func checkWidths(sidebar:Bool, primary:Bool, query:String) {
            _ = rowCount()
            let table = descendants(view,NSTableView.self).first { ($0.frame.width < 300) == sidebar }!
            let scroll = table.enclosingScrollView!
            let field = descendants(view,NSSearchField.self).first { ($0.identifier == SettingsSearch.primaryID) == primary }!
            func measure(_ value:String) -> [CGFloat] {
                field.stringValue = value
                field.delegate?.controlTextDidChange?(Notification(name:NSControl.textDidChangeNotification,object:field))
                _ = rowCount()
                let widths = [scroll.contentSize.width] + table.tableColumns.map(\.width)
                return widths
            }
            let full = measure("")
            let count = table.numberOfRows
            let filtered = measure(query)
            precondition(table.numberOfRows > 0 && table.numberOfRows < count)
            let empty = measure("NoMatchCmdlessXYZ")
            precondition(table.numberOfRows == 0)
            let restored = measure("")
            print("Stable widths",scroll.scrollerStyle == .legacy ? "legacy" : "overlay",full,filtered,empty,restored)
            precondition(full == filtered && full == empty && full == restored)
        }
        checkWidths(sidebar:false,primary:false,query:"Copy")
        model.settings.apps = Dictionary(uniqueKeysWithValues:(0..<30).map { ("local.test.App\($0)",Profile(mode:.inherit)) })
        checkWidths(sidebar:true,primary:true,query:"Safari")
        model.settings.apps = [:]
        model.section = .shortcuts
        checkWidths(sidebar:false,primary:true,query:"Copy")
        model.section = .general
        model.settings.beginPause(.fiveMinutes)
        model.status = "Paused"
        model.live = false
        precondition(model.pauseDescription.hasPrefix("Paused until "))
        model.settings.beginPause(.manual)
        precondition(model.pauseDescription == "Paused")
        model.settings.apps[Rule.safari] = Profile(mode:.disabled)
        model.settings.enabled = false
        model.restoreDefaults()
        precondition(model.layout.mode == .physical)
        precondition(model.settings.enabled && model.settings.apps.isEmpty && model.settings.onboarded)
    }
}
