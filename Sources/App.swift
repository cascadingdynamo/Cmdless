import SwiftUI
import Carbon
import ServiceManagement

final class Model: ObservableObject {
    let monitor = Monitor()
    @Published var section = Pane.general
    @Published private(set) var layout = KeyLayout.us
    private var inputObserver: NSObjectProtocol?
    private func reloadLayout(_ mode:LayoutMode) {
        let next = KeyLayout.current(mode)
        guard next != layout else { return }
        monitor.applyLayout(next)
        layout = next
    }
    func chooseLayout(_ mode:LayoutMode) {
        if !previewing { UserDefaults.standard.set(mode.rawValue,forKey:LayoutMode.preference) }
        reloadLayout(mode)
    }
    deinit {
        if let inputObserver { DistributedNotificationCenter.default().removeObserver(inputObserver) }
    }
    @Published var voiceOver = false
    private var readerObserver: NSKeyValueObservation?
    private func setVoiceOver(_ enabled:Bool) {
        guard voiceOver != enabled else { return }
        monitor.voiceOver = enabled
        voiceOver = enabled
    }
    @Published var sourceApp: String?
    private let previewing: Bool
    private let configurationStore: UserDefaults
    @Published private(set) var needsRecovery = false
    @Published var settings: Settings {
        didSet {
            if previewing || needsRecovery { return }
            if let data = try? JSONEncoder().encode(settings) {
                configurationStore.set(data,forKey:"configuration")
            }
            monitor.update(settings)
            refresh()
        }
    }
    @Published var status = "Starting"
    @Published var live = false
    @Published var trusted = false
    @Published var notice = ""
    @Published var login: SMAppService.Status = .notRegistered
    var refresh: () -> Void = {}
    init(preview: Settings? = nil, configurationStore: UserDefaults = .standard) {
        self.configurationStore = configurationStore
        previewing = preview != nil
        if let preview { settings = preview; return }
        if let raw = configurationStore.object(forKey:"configuration") {
            if let data = raw as? Data, let value = Settings.decode(data) { settings = value }
            else {
                settings = Settings(enabled:false)
                needsRecovery = true
            }
        } else { settings = Settings() }
    }
    func start() {
        setVoiceOver(NSWorkspace.shared.isVoiceOverEnabled)
        readerObserver = NSWorkspace.shared.observe(\.isVoiceOverEnabled,options:.new) { [weak self] _,_ in
            DispatchQueue.main.async { self?.setVoiceOver(NSWorkspace.shared.isVoiceOverEnabled) }
        }
        let defaults = UserDefaults.standard
        let mode = LayoutMode.initial(defaults.string(forKey:LayoutMode.preference),
                                      upgrading:defaults.data(forKey:"configuration") != nil)
        if needsRecovery { reloadLayout(mode) } else { chooseLayout(mode) }
        monitor.refreshLayout = { [weak self] in
            guard let self else { return }
            self.reloadLayout(self.layout.mode)
        }
        let name = Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String)
        inputObserver = DistributedNotificationCenter.default().addObserver(forName:name,object:nil,queue:.main) {
            [weak self] _ in self?.monitor.refreshLayout()
        }
        monitor.cutChanged = { [weak self] in self?.refresh() }
        monitor.pause = { [weak self] in self?.settings.beginPause(.manual) }
        monitor.deadlineReached = { [weak self] in
            guard let self else { return }
            var value = self.settings
            if value.expirePause() { self.settings = value }
        }
        monitor.status = { [weak self] status,live,trusted in
            guard let self, self.status != status || self.live != live || self.trusted != trusted else { return }
            if self.status != status { self.status = status }
            if self.live != live { self.live = live }
            if self.trusted != trusted { self.trusted = trusted }
            self.refresh()
        }
        monitor.start(settings)
    }
    var pauseDescription: String {
        guard let end = settings.pauseUntil, settings.paused else { return status }
        return "Paused until " + end.formatted(date:.omitted,time:.shortened)
    }
    func replaceUnreadableSettings() {
        guard needsRecovery else { return }
        // Only the confirmed recovery action may replace the original payload.
        needsRecovery = false
        settings = Settings(enabled:false,onboarded:true)
    }
    func restoreDefaults() {
        if !previewing {
            let service = SMAppService.mainApp
            if service.status == .enabled || service.status == .requiresApproval {
                do { try service.unregister() }
                catch {
                    notice = "Couldn’t turn off launch at login. Settings were kept. " + error.localizedDescription
                    return
                }
            }
            login = service.status
        }
        notice = ""
        if !previewing { UserDefaults.standard.removeObject(forKey:LayoutMode.preference) }
        reloadLayout(.physical)
        settings.restoreDefaults()
    }
    func setLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            notice = ""
        } catch { notice = error.localizedDescription }
        login = SMAppService.mainApp.status
    }
    @Published private(set) var requestedAccess = false
    private var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String ?? ""
    }
    func requestAccessIfNeeded() {
        if AccessibilitySetup.shouldRequest(settings,trusted:trusted,build:buildNumber,
            lastRequest:UserDefaults.standard.string(forKey:"accessibilityRequestBuild")) {
            requestAccess()
        }
    }
    func deferSetup() {
        UserDefaults.standard.set(buildNumber,forKey:"accessibilityRequestBuild")
        settings.onboarded = true
    }
    func requestAccess() {
        guard !previewing else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, !AXIsProcessTrusted() else { return }
            self.requestedAccess = true
            UserDefaults.standard.set(self.buildNumber,forKey:"accessibilityRequestBuild")
            let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            _ = AXIsProcessTrustedWithOptions([prompt:true] as CFDictionary)
        }
    }
    func permissions() {
        // Let menu tracking finish. Prompting AX while opening the pane can
        // leave the system dialog and System Settings competing for focus.
        DispatchQueue.main.async {
            let pane = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
            if !NSWorkspace.shared.open(pane) {
                let alert = NSAlert()
                alert.messageText = "Open Accessibility Settings manually"
                alert.informativeText = "In System Settings, choose Privacy & Security → Accessibility. Use + to add this copy of Cmdless."
                alert.runModal()
            }
        }
    }
    func toggleApp(_ id: String, game: Bool) {
        var profile = settings.profile(id,game:game)
        profile.toggle()
        settings.apps[id] = profile
    }
}

enum Pane: String, CaseIterable {
    case general = "General", shortcuts = "Shortcuts", applications = "Applications", about = "About"
}

private final class SettingsWindow: NSWindow {
    override func cancelOperation(_ sender: Any?) {
        if attachedSheet == nil { performClose(sender) }
        else { super.cancelOperation(sender) }
    }
}

#if !RENDER
@main
#endif
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
    private let model = Model()
    private var item: NSStatusItem?
    private var displayedLogo: MenuLogo?
    private var window: NSWindow?
    private var currentID = ""
    private var currentGame = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Launch Services may start separate copies from different build directories.
        if let id = Bundle.main.bundleIdentifier,
           let first = NSRunningApplication.runningApplications(withBundleIdentifier:id)
            .filter({ !$0.isTerminated }).min(by:{ a,b in
                if let x = a.launchDate, let y = b.launchDate, x != y { return x < y }
                return a.processIdentifier < b.processIdentifier
            }),
           first.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            first.activate(options:[])
            if let url = first.bundleURL {
                NSWorkspace.shared.openApplication(at:url,configuration:.init()) { _,_ in NSApp.terminate(nil) }
            } else { NSApp.terminate(nil) }
            return
        }
        model.refresh = { [weak self] in self?.updateIcon() }
        model.start()
        model.requestAccessIfNeeded()
        // A returning user can renew trust directly from the status menu.
        // Do not materialize a SwiftUI window simply because the build changed.
        if !model.settings.onboarded || !model.settings.showIcon { openSettings() }
    }
    private var editMenuInstalled = false
    private func installEditMenu() {
        guard !editMenuInstalled else { return }
        editMenuInstalled = true
        let bar = NSMenu()
        let edit = NSMenu(title:"Edit")
        bar.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu = NSMenu(title:"Cmdless")
        bar.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu = edit
        for (name,action,key) in [("Cut","cut:","x"),("Copy","copy:","c"),
                                  ("Paste","paste:","v"),("Select All","selectAll:","a")] {
            edit.addItem(withTitle:name,action:NSSelectorFromString(action),keyEquivalent:key)
        }
        edit.addItem(.separator())
        edit.addItem(withTitle:"Close Window",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        edit.addItem(withTitle:"Find",action:#selector(findShortcut),keyEquivalent:"f").target = self
        bar.items.first?.submenu?.addItem(withTitle:"Settings…",action:#selector(openSettings),keyEquivalent:",").target = self
        NSApp.mainMenu = bar
        for (index,pane) in Pane.allCases.enumerated() {
            let item = edit.addItem(withTitle:pane.rawValue,action:#selector(changePane(_:)),keyEquivalent:String(index+1))
            item.tag = index
            item.target = self
        }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication,hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return true
    }
    func applicationWillTerminate(_ notification: Notification) { model.monitor.stop() }

    private func updateIcon() {
        if !model.settings.showIcon {
            if let item { NSStatusBar.system.removeStatusItem(item); self.item = nil }
            return
        }
        if item == nil {
            let entry = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
            let menu = NSMenu()
            menu.delegate = self
            entry.menu = menu
            item = entry
            displayedLogo = nil
        }
        let logo: MenuLogo = model.monitor.cutPending ? .cut : model.live ? .active :
            model.settings.paused || !model.settings.enabled ? .paused :
            model.status == "Passing through" || model.status == "Secure Input" ? .bypass : .unavailable
        if displayedLogo != logo {
            item?.button?.image = logo.image
            displayedLogo = logo
        }
        let state = model.monitor.cutPending ? "Finder cut pending. Press Control V to move or Escape to cancel." : model.pauseDescription
        item?.button?.setAccessibilityLabel("Cmdless, "+state)
        item?.button?.toolTip = "Cmdless · "+state
    }
    // AppKit may supply a gear for Settings. Keep the status menu text-only
    // without changing the status button artwork or keyboard equivalents.
    static func alignStatusMenu(_ menu: NSMenu) {
        for row in menu.items where !row.isSeparatorItem {
            row.image = nil
            #if compiler(>=6.4)
            if #available(macOS 27.0, *) { row.preferredImageVisibility = .hidden }
            #endif
        }
    }
    func menuNeedsUpdate(_ menu: NSMenu) {
        model.monitor.refreshStatus()
        menu.removeAllItems()
        defer { Self.alignStatusMenu(menu) }
        func add(_ title:String, _ action:Selector?, _ checked:Bool = false, _ key:String = "") {
            let row = menu.addItem(withTitle:title,action:action,keyEquivalent:key)
            row.target = self
            row.state = checked ? .on : .off
        }
        let front = NSWorkspace.shared.frontmostApplication
        let name = front?.localizedName ?? "current app"
        let excluded = model.status == "Passing through"
        add(model.live ? "Active in "+name : excluded ? "Passing through in "+name : model.pauseDescription,nil)
        if model.monitor.cutPending {
            add("Finder cut pending · Ctrl+V to move",nil)
            add("Cancel Cut",#selector(cancelCut))
        }
        if model.needsRecovery {
            add("Review Saved Settings…",#selector(openSettings))
            menu.addItem(.separator())
            add("Quit Cmdless",#selector(quit),false,"q")
            return
        }
        if model.settings.spotlightKey != nil && NSEvent.modifierFlags.contains(.option) {
            add("Spotlight · " + model.monitor.spotlightStatus,nil)
        }
        if model.live && model.layout.limited { add("Limited shortcuts · Unknown layout",nil) }
        if model.trusted && model.status.contains("Retry") { add("Retry",#selector(retry)) }
        if !model.trusted {
            add("Request Accessibility Permission…",#selector(requestPermission))
            add("Open Accessibility Settings…",#selector(permission))
            add("Show Cmdless in Finder",#selector(revealApp))
        }
        menu.addItem(.separator())
        if model.settings.enabled {
            if model.settings.paused {
                add("Resume Translation",#selector(resume))
                if model.settings.pauseUntil != nil {
                    add("Keep Paused Until Resumed",#selector(pauseManually))
                }
            } else {
                let entry = menu.addItem(withTitle:"Pause Translation",action:nil,keyEquivalent:"")
                let submenu = NSMenu()
                for length in PauseLength.allCases {
                    let title = length == .manual ? "Quick Pause" +
                        (model.voiceOver ? "" : "    " + model.layout.label(model.settings.emergency)) : length.title
                    let row = submenu.addItem(withTitle:title,action:#selector(startPause(_:)),keyEquivalent:"")
                    row.target = self
                    if length == .manual {
                        let shortcut = model.voiceOver ? "" : ", " + model.layout.spoken(model.settings.emergency)
                        row.setAccessibilityLabel("Quick Pause until resumed" + shortcut)
                    }
                    row.tag = length.rawValue
                    if length == .manual { submenu.addItem(.separator()) }
                }
                entry.submenu = submenu
            }
        } else { add("Enable Translation",#selector(toggle)) }
        if let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier,
           id != Bundle.main.bundleIdentifier, id != "com.apple.loginwindow" {
            currentID = id
            currentGame = isGameBundle(app.bundleURL)
            let disabled = model.settings.profile(id,game:currentGame).mode == .disabled
            add((disabled ? "Enable for " : "Disable for ")+(app.localizedName ?? id),#selector(toggleApp))
        }
        menu.addItem(.separator())
        if model.settings.onboarded { add("Shortcuts…",#selector(shortcuts)) }
        add("Settings…",#selector(openSettings),false,",")
        add("Quit Cmdless",#selector(quit),false,"q")
    }
    @objc func toggle() {
        var next = model.settings
        next.setEnabled(true)
        model.settings = next
    }
    @objc func retry() { model.monitor.retry() }
    @objc func shortcuts() { model.section = .shortcuts; openSettings() }
    @objc func changePane(_ sender:NSMenuItem) {
        guard model.settings.onboarded else { return }
        model.section = Pane.allCases[sender.tag]
    }
    func windowWillClose(_ notification:Notification) {
        guard let closing = notification.object as? NSWindow, closing === window else { return }
        model.monitor.recordingPause = false
        model.sourceApp = nil
        window = nil
        // Drop the hosting tree even if AppKit keeps the closing window alive.
        DispatchQueue.main.async { [weak closing] in closing?.contentViewController = nil }
    }
    @objc private func findShortcut() {
        guard model.settings.onboarded, window?.attachedSheet == nil else { return }
        if model.section != .shortcuts && model.section != .applications { shortcuts() }
        DispatchQueue.main.async { [weak self] in
            func find(_ view: NSView) -> NSSearchField? {
                if let field = view as? NSSearchField, field.identifier == SettingsSearch.primaryID { return field }
                for child in view.subviews { if let match = find(child) { return match } }
                return nil
            }
            if let root = self?.window?.contentView, let field = find(root) { field.selectText(nil) }
        }
    }
    @objc func startPause(_ sender:NSMenuItem) {
        if let length = PauseLength(rawValue:sender.tag) { model.settings.beginPause(length) }
    }
    @objc func pauseManually() { model.settings.beginPause(.manual) }
    @objc func resume() { model.settings.resume() }
    @objc func toggleApp() { model.toggleApp(currentID,game:currentGame) }
    @objc func cancelCut() { model.monitor.cancelCut() }
    @objc func revealApp() { NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL]) }
    @objc func requestPermission() { model.requestAccess() }
    @objc func permission() { model.permissions() }
    @objc func quit() { NSApp.terminate(nil) }
    @objc func openSettings() {
        if let front = NSWorkspace.shared.frontmostApplication, front.activationPolicy == .regular,
           front.bundleIdentifier != Bundle.main.bundleIdentifier {
            model.sourceApp = front.bundleIdentifier
        }
        if window == nil {
            installEditMenu()
            let host = NSHostingController(rootView:Preferences(model:model))
            let panel = SettingsWindow(contentViewController:host)
            panel.styleMask = [.titled,.closable,.miniaturizable]
            panel.title = "Cmdless"
            panel.delegate = self
            panel.isReleasedWhenClosed = false
            panel.center()
            window = panel
        }
        model.login = SMAppService.mainApp.status
        NSApp.activate(ignoringOtherApps:true)
        window?.deminiaturize(nil)
        window?.makeKeyAndOrderFront(nil)
    }
}
