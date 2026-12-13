import SwiftUI
import ServiceManagement

typealias ViewState<Value> = SwiftUI.State<Value>

private struct BrandIcon: View {
    private static let artwork: NSImage? = {
        for (name,ext) in [("CmdlessKey","png"),("Cmdless","icns")] {
            if let url = Bundle.main.url(forResource:name,withExtension:ext),
               let image = NSImage(contentsOf:url), image.isValid { return image }
        }
        return nil
    }()
    var body: some View {
        Group {
            if let image = Self.artwork {
                Image(nsImage:image).resizable().interpolation(.high).scaledToFit()
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius:18).fill(.blue.gradient).padding(8)
                    Image(systemName:"control").font(.system(size:40,weight:.bold)).foregroundStyle(.white)
                }
            }
        }.accessibilityHidden(true)
    }
}

private enum LayoutSnapshot: EnvironmentKey {
    static let defaultValue = KeyLayout.us
}
extension EnvironmentValues {
    var shortcutLayout: KeyLayout {
        get { self[LayoutSnapshot.self] }
        set { self[LayoutSnapshot.self] = newValue }
    }
}

struct Preferences: View {
    @ObservedObject var model: Model
    @ViewState private var showLicense = false
    @ViewState private var resetAll = false
    @ViewState private var recording = false
    var body: some View {
        Group {
            if model.needsRecovery {
                VStack(spacing:16) {
                    Text("Cmdless couldn’t read your settings").font(.title2.bold())
                    Text("Translation is off. Your saved profiles are untouched. If you used a newer version, reopen it to keep your settings.")
                        .frame(width:420).multilineTextAlignment(.center)
                    HStack {
                        Button("Quit Cmdless") { NSApp.terminate(nil) }
                        Button("Reset Saved Shortcuts…") { resetAll = true }
                            .alert("Replace unreadable settings?",isPresented:$resetAll) {
                                Button("Cancel",role:.cancel) {}
                                Button("Replace Settings",role:.destructive) { model.replaceUnreadableSettings() }
                            } message: {
                                Text("This permanently replaces saved app profiles and shortcut preferences with defaults. Translation stays off.")
                            }
                    }
                }
            } else if !model.settings.onboarded { welcome }
            else {
                VStack(spacing:0) {
                    Picker("Settings",selection:$model.section) {
                        ForEach(Pane.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                    }.labelsHidden().accessibilityLabel("Settings section").pickerStyle(.segmented).frame(width:480).padding(.vertical,12)
                    Divider()
                    Group {
                        switch model.section {
                        case .general: general
                        case .shortcuts: RulesView(settings:$model.settings,app:nil)
                        case .applications: Applications(settings:$model.settings,source:model.sourceApp).id(model.sourceApp)
                        case .about: about
                        }
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                }
            }
        }
        .environment(\.shortcutLayout,model.layout)
        .frame(width:800,height:592)
        .onChange(of:model.voiceOver) { enabled in if enabled { recording = false } }
        .sheet(isPresented:$recording,onDismiss:{ model.monitor.recordingPause = false }) {
            PauseRecorder { chord in
                if let chord { model.settings.emergency = chord }
                recording = false
            }
        }
    }
    var welcome: some View {
        VStack(spacing:18) {
            BrandIcon().frame(width:100,height:100)
            Text("Keep Control.").font(.largeTitle.bold())
            Text("Copy with Ctrl+C. Paste with Ctrl+V.\nYour Mac shortcuts still work, and terminals keep their native controls.")
            if model.trusted {
                health.frame(width:420)
                Button("Get Started") { model.settings.onboarded = true }.keyboardShortcut(.defaultAction)
            } else {
                Text("Allow Accessibility so Cmdless can translate shortcuts and check which control has focus. It never saves your typing.").foregroundStyle(.secondary).frame(width:400)
                HStack {
                    Button("Set Up Later") { model.deferSetup() }
                    if model.requestedAccess {
                        Button("Open Accessibility Settings…") { model.permissions() }.keyboardShortcut(.defaultAction)
                    } else {
                        Button("Request Access…") { model.requestAccess() }.keyboardShortcut(.defaultAction)
                    }
                }
            }
        }.multilineTextAlignment(.center)
    }
    private var explanation: String {
        switch model.status {
        case "Active": return model.layout.limited ? "Only layout-independent shortcuts are available." : "Your Windows shortcuts are ready."
        case "Disabled": return "Turn on Cmdless to translate shortcuts."
        case "Paused": return model.settings.pauseUntil == nil
            ? "Your keyboard is using native shortcuts until you resume."
            : "Translation will resume automatically."
        case "Secure Input": return "Translation is suspended while input is protected."
        case "Passing through": return "Native shortcuts are preserved for this application."
        case "Accessibility required": return "Allow Cmdless in Privacy & Security → Accessibility. If you replaced a build, remove the old entry and add this copy."
        default: return "Keyboard input passes through while the engine is unavailable."
        }
    }
    var health: some View {
        HStack(spacing:12) {
            Image(systemName:model.live ? "checkmark.circle.fill" : model.settings.paused ? "pause.circle.fill" : "info.circle.fill")
                .font(.title).foregroundStyle(model.live ? Color.green : Color.secondary).accessibilityHidden(true)
            VStack(alignment:.leading,spacing:3) {
                Text(model.live ? "Cmdless is active" : model.pauseDescription).font(.headline)
                Text(explanation).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            }
            Spacer()
            if model.settings.paused && model.settings.enabled {
                if model.settings.pauseUntil != nil {
                    Button("Keep Paused") { model.settings.beginPause(.manual) }
                        .help("Cancel automatic resume")
                }
                Button("Resume") { model.settings.resume() }
            } else if !model.trusted {
                if model.requestedAccess {
                    Button("System Settings…") { model.permissions() }
                } else {
                    Button("Request Access…") { model.requestAccess() }
                }
            } else if model.status.contains("Retry") {
                Button("Retry") { model.monitor.retry() }
            } else if model.live {
                Menu("Pause") {
                    ForEach(PauseLength.allCases,id:\.self) { length in
                        Button(length.title) { model.settings.beginPause(length) }
                    }
                }.fixedSize()
            }
        }
    }
    private func settingRow<Control:View>(_ title:String,_ hint:String,
                                         @ViewBuilder control:() -> Control) -> some View {
        HStack(spacing:12) {
            VStack(alignment:.leading,spacing:2) {
                Text(title)
                Text(hint).font(.caption).foregroundStyle(.secondary)
            }.accessibilityHidden(true)
            Spacer(minLength:0)
            control().fixedSize().frame(width:200,alignment:.trailing)
                .accessibilityLabel(title).accessibilityHint(hint)
        }
    }
    var general: some View {
        Form {
            Section { health.padding(.vertical,5) }
            Section("Translation") {
                Toggle("Enable Cmdless",isOn:Binding(get:{model.settings.enabled},set:{ value in
                    var s = model.settings
                    s.setEnabled(value)
                    model.settings = s
                }))
                settingRow("Keyboard layout",model.layout.summary) {
                    Picker("Keyboard layout",selection:Binding(get:{ model.layout.mode },set:model.chooseLayout)) {
                        ForEach(LayoutMode.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                    }.labelsHidden()
                }
                settingRow("Tap Win for Spotlight","Also applies to Command. Sends Command-Space on a quick tap alone.") {
                    Picker("Tap Win for Spotlight",selection:$model.settings.spotlightKey) {
                        Text("Off").tag(nil as SpotlightKey?)
                        ForEach(SpotlightKey.allCases,id:\.self) { Text($0.rawValue).tag(Optional($0)) }
                    }.labelsHidden()
                }
                settingRow("Quick Pause",model.voiceOver
                    ? "VoiceOver has priority. Use this button or the menu bar."
                    : "Pause until you resume. Select the shortcut to change it.") {
                    if model.voiceOver {
                        Button(model.settings.paused ? "Resume" : "Pause Now") {
                            if model.settings.paused { model.settings.resume() }
                            else { model.settings.beginPause(.manual) }
                        }.disabled(!model.settings.enabled)
                         .accessibilityValue(model.settings.paused ? "Resume" : "Pause Now")
                    } else {
                        Button(model.layout.label(model.settings.emergency,windows:true)) {
                            model.monitor.recordingPause = true
                            recording = true
                        }.accessibilityValue(model.layout.spoken(model.settings.emergency))
                    }
                }
            }
            Section("Startup & Appearance") {
                Toggle("Launch at login",isOn:Binding(get:{ model.login == .enabled || model.login == .requiresApproval },set:model.setLogin))
                if model.login == .requiresApproval {
                    Button("Approve in Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                }
                Toggle("Show menu bar icon",isOn:$model.settings.showIcon)
                if !model.settings.showIcon {
                    Text("Open Cmdless again from Applications to return here.").font(.caption)
                }
            }
            Section {
                HStack {
                    if model.trusted { Label("Accessibility granted",systemImage:"checkmark.shield").foregroundStyle(.secondary) }
                    Spacer()
                    Button("Restore All Defaults…") { resetAll = true }
                        .alert("Restore all Cmdless defaults?",isPresented:$resetAll) {
                            Button("Cancel",role:.cancel) {}
                            Button("Restore All Defaults",role:.destructive) { model.restoreDefaults() }
                        } message: {
                            Text("This removes all custom shortcuts and app profiles, turns off the Spotlight tap, restores US physical positions and Quick Pause, turns translation and the menu bar icon on, and turns launch at login off. Accessibility permission stays unchanged.")
                        }
                    Button("Quit Cmdless") { NSApp.terminate(nil) }
                }
                if !model.notice.isEmpty { Text(model.notice).foregroundStyle(.orange) }
            }
        }.formStyle(.grouped)
    }
    @ViewState private var checking = false
    @ViewState private var updateMessage = ""
    @ViewState private var newer = false
    var about: some View {
        let current = Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "dev"
        let preview = Bundle.main.object(forInfoDictionaryKey:"CmdlessPreview") as? String
        let source = ReleaseSource(Bundle.main.object(forInfoDictionaryKey:"CmdlessReleasesURL") as? String)
        return VStack(spacing:12) {
            BrandIcon().frame(width:90,height:90)
            Text("Cmdless").font(.title.bold())
            Text("Keep Control.").font(.headline)
            Text("Version "+current+(preview.map { " Preview "+$0 } ?? "")+" · macOS 13+")
            if let source {
                UpdateControl(checking:checking,message:updateMessage,release:newer ? source.page : nil) {
                    checking = true
                    updateMessage = ""
                    newer = false
                    Task { @MainActor in
                        defer { checking = false }
                        do {
                            if let tag = try await source.check(current:current,preview:preview.flatMap(Int.init)) {
                                updateMessage = "Available: "+tag
                                newer = true
                            } else { updateMessage = "Up to date" }
                        } catch { updateMessage = "Couldn’t check GitHub. Try again later." }
                    }
                }
            }
            Text("No keyboard history, clipboard access, or analytics. Settings stay on this Mac.").frame(width:420)
            Text("British, German and French layouts are in preview. Focus detection, function keys and browser commands vary by app and keyboard. Finder file cutting is unavailable.").frame(width:430)
            Button("Read Documentation") {
                if let url = Bundle.main.url(forResource:"README",withExtension:"md") { NSWorkspace.shared.open(url) }
            }
            Button("MIT License") { showLicense = true }
                .buttonStyle(.link)
                .sheet(isPresented:$showLicense) {
                    VStack(alignment:.leading,spacing:16) {
                        if let url = Bundle.main.url(forResource:"LICENSE",withExtension:nil),
                           let license = try? String(contentsOf:url,encoding:.utf8) {
                            ScrollView {
                                Text(license).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading)
                            }
                        }
                        HStack {
                            Spacer()
                            Button("Done") { showLicense = false }.keyboardShortcut(.defaultAction)
                        }
                    }.multilineTextAlignment(.leading).padding(24).frame(width:580,height:460)
                }
        }.multilineTextAlignment(.center)
    }
}

struct SettingsRow: View {
    let title: String
    let symbol: String
    var artwork: NSImage?
    var off = false

    var body: some View {
        HStack(spacing:8) {
            Group {
                if let artwork { Image(nsImage:artwork).resizable().scaledToFit() }
                else { Image(systemName:symbol).font(.system(size:14)).foregroundStyle(.secondary) }
            }.frame(width:18,height:18).accessibilityHidden(true)
            Text(title).lineLimit(1)
            Spacer(minLength:0)
            if off { Text("Off").font(.caption).foregroundStyle(.secondary) }
        }.frame(height:24).contentShape(Rectangle())
    }
}

struct SettingsSplit<Sidebar:View,Detail:View>: View {
    @Binding var search: String
    let placeholder: String
    @ViewBuilder let sidebar: () -> Sidebar
    @ViewBuilder let detail: () -> Detail
    var body: some View {
        HStack(spacing:0) {
            VStack(spacing:10) {
                SettingsSearch(text:$search,placeholder:placeholder,primary:true)
                    .padding([.horizontal,.top],10)
                sidebar()
            }
            .listStyle(.inset)
            .scrollContentBackground(.hidden)
            .frame(width:210)
            .background(Color(nsColor:.controlBackgroundColor))
            Divider()
            VStack(alignment:.leading,spacing:10) { detail() }
                .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
                .padding(16)
        }
    }
}

struct AppChoice: Identifiable {
    let id: String
    let name: String
    let url: URL?
    let game: Bool

    static func discover(saved:Set<String>, source:String?, added:URL? = nil) -> [Self] {
        let workspace = NSWorkspace.shared
        var urls = [String:URL]()
        for app in workspace.runningApplications where app.activationPolicy == .regular {
            if let id = app.bundleIdentifier { urls[id] = app.bundleURL }
        }
        if let added, let id = Bundle(url:added)?.bundleIdentifier { urls[id] = added }
        var ids = saved.union(urls.keys).union(Settings.exceptions + Rule.browsers + [Rule.finder])
        if let source { ids.insert(source) }
        return ids.compactMap { id -> Self? in
            guard id != Bundle.main.bundleIdentifier && id != "com.apple.loginwindow" else { return nil }
            let url = urls[id] ?? workspace.urlForApplication(withBundleIdentifier:id)
            guard url != nil || saved.contains(id) || source == id else { return nil }
            return Self(id:id, name:url?.deletingPathExtension().lastPathComponent ?? id,
                        url:url,game:isGameBundle(url))
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

// Fetch icons when a row is realized, not for every installed app on every refresh.
private struct ApplicationRow: View {
    let item: AppChoice
    @ViewState private var icon: NSImage?
    var body: some View {
        SettingsRow(title:item.name,symbol:"app",artwork:icon)
            .task(id:item.url) {
                icon = item.url.map { NSWorkspace.shared.icon(forFile:$0.path) }
            }
    }
}

struct Applications: View {
    @Binding var settings: Settings
    let source: String?
    @ViewState private var resetID: String?
    @ViewState private var selected: String?
    @ViewState private var choices = [AppChoice]()
    @ViewState private var discoveredProfiles = Set<String>()
    @ViewState private var error = ""
    @ViewState private var search = ""
    private var visible: [AppChoice] {
        choices.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.id.localizedCaseInsensitiveContains(search) }
    }
    private var choice: AppChoice? { visible.first { $0.id == selected } }
    private func row(_ item:AppChoice) -> some View {
        ApplicationRow(item:item)
            .tag(item.id).help(item.id)
    }
    var body: some View {
        SettingsSplit(search:Binding(get:{ search },set:{ value in
            search = value
            if choice == nil { selected = visible.first?.id }
        }),placeholder:"Search applications") {
            VStack(spacing:10) {
                List(selection:$selected) {
                    if let pinned = visible.first(where:{ $0.id == source }) {
                        Section("Last Active") { row(pinned) }
                    }
                    let others = visible.filter { $0.id != source }
                    let saved = others.filter { settings.apps[$0.id] != nil }
                    let available = others.filter { settings.apps[$0.id] == nil }
                    if !saved.isEmpty {
                        Section("Saved Profiles") { ForEach(saved) { row($0) } }
                    }
                    if !available.isEmpty {
                        Section("Applications") { ForEach(available) { row($0) } }
                    }
                }.accessibilityLabel("Applications")
                .background(StableScrollGutter())
                Button("Add Application…",action:choose)
                if !error.isEmpty { Text(error).font(.caption) }
            }.padding(.bottom,12)
        } detail: {
            if let item = choice {
                let id = item.id
                let mode = settings.profile(id,game:item.game).mode
                HStack(alignment:.firstTextBaseline) {
                    Text(item.name).font(.title3.bold()).lineLimit(1)
                    Spacer()
                    Text(id).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                }
                Picker("Mode",selection:Binding(get:{ mode },set:{ next in
                    var p = settings.profile(id,game:item.game)
                    p.select(next)
                    settings.apps[id] = p
                })) {
                    ForEach(Mode.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).labelsHidden().accessibilityLabel("Shortcut mode for "+item.name)
                if mode == .disabled {
                    VStack(spacing:8) {
                        Image(systemName:"keyboard").font(.largeTitle).foregroundStyle(.secondary)
                        Text("Native shortcuts only").font(.headline)
                        Text("Cmdless passes all keys through to "+item.name+".")
                            .foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {
                    RulesView(settings:$settings,app:id,readOnly:mode == .inherit).id(id)
                }
                HStack {
                    Spacer()
                    Button("Restore App Defaults…") { resetID = id }.disabled(settings.apps[id] == nil)
                }
            } else {
                Text(visible.isEmpty ? "No matching applications" : "Choose an application.")
                    .foregroundStyle(.secondary).frame(maxWidth:.infinity,maxHeight:.infinity)
            }
        }
        .onAppear {
            reload()
            selected = source ?? choices.first(where:{ $0.id == "com.apple.Terminal" })?.id ?? choices.first?.id
        }
        .onChange(of:Set(settings.apps.keys)) { keys in
            // A mode edit in the existing list should not rediscover every app.
            if !keys.isSubset(of:Set(choices.map(\.id))) || !discoveredProfiles.isSubset(of:keys) {
                reload()
            }
            discoveredProfiles = keys
            if choice == nil { selected = visible.first?.id }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.didLaunchApplicationNotification)) { note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.activationPolicy == .regular else { return }
            reload()
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.didTerminateApplicationNotification)) { note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  choices.contains(where:{ $0.id == app.bundleIdentifier }) else { return }
            reload()
            if choice == nil { selected = visible.first?.id }
        }
        .alert("Restore defaults for "+(choice?.name ?? "this app")+"?",isPresented:Binding(
            get:{resetID != nil},set:{ if !$0 { resetID = nil } }
        ),presenting:resetID) { id in
            Button("Cancel",role:.cancel) {}
            Button("Restore App Defaults",role:.destructive) {
                settings.restoreProfile(id)
            }
        } message: { id in
            let mode = Settings().profile(id,game:choice?.game ?? false).mode
            Text("This removes only this app’s overrides and sets its mode to "+mode.rawValue+". Global shortcuts and all other apps stay unchanged.")
        }
    }
    private func reload(added:URL? = nil) {
        discoveredProfiles = Set(settings.apps.keys)
        choices = AppChoice.discover(saved:discoveredProfiles,source:source,added:added)
    }
    private func choose() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath:"/Applications")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let id = Bundle(url:url)?.bundleIdentifier, id != Bundle.main.bundleIdentifier else {
            error = "Choose another application."
            return
        }
        error = ""
        search = ""
        settings.apps[id] = settings.profile(id,game:isGameBundle(url))
        reload(added:url)
        selected = id
    }
}

private struct PauseRecorder: View {
    @Environment(\.shortcutLayout) private var layout
    let finish: (Chord?) -> Void
    @ViewState private var invalid = false
    @ViewState private var pressed = ""
    var body: some View {
        VStack(spacing:16) {
            Text("Quick Pause").font(.title2.bold())
            Text("Press Control + Shift + Option and a letter.").foregroundStyle(.secondary)
            RecorderField { event in
                if event.type == .flagsChanged {
                    let flags = event.modifierFlags
                    pressed = [(NSEvent.ModifierFlags.control,"⌃"),(.shift,"⇧"),(.option,"⌥"),(.command,"⌘")]
                        .filter { flags.contains($0.0) }.map(\.1).joined(separator:" ")
                    invalid = false
                    return
                }
                if event.keyCode == 53 { finish(nil); return }
                guard let cg = event.cgEvent else { return }
                let chord = Chord(cg)
                if layout.acceptsPauseRecording(chord) { finish(chord) } else { invalid = true }
            }.frame(width:240,height:44)
                .background(.background,in:RoundedRectangle(cornerRadius:7))
                .overlay(RoundedRectangle(cornerRadius:7).stroke(Color.accentColor,lineWidth:2))
                .overlay(Text(pressed.isEmpty ? "Type shortcut…" : pressed+"  …")
                    .font(.headline).allowsHitTesting(false))
                .accessibilityLabel("Record Quick Pause")
                .accessibilityValue(pressed)
            if invalid { Text("Use all three modifiers and a letter A–Z.").foregroundStyle(.orange) }
            HStack {
                Button("Restore Default") { finish(Settings().emergency) }
                Spacer()
                Button("Cancel") { finish(nil) }.keyboardShortcut(.cancelAction)
            }
        }.padding(24).frame(width:420)
    }
}

private struct RecorderField: NSViewRepresentable {
    let receive: (NSEvent) -> Void
    final class Field: NSView {
        var receive: ((NSEvent) -> Void)?
        override var acceptsFirstResponder: Bool { true }
        override func flagsChanged(with event:NSEvent) { receive?(event) }
        override func mouseDown(with event:NSEvent) { window?.makeFirstResponder(self) }
        override func keyDown(with event:NSEvent) { if !event.isARepeat { receive?(event) } }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            DispatchQueue.main.async { self.window?.makeFirstResponder(self) }
        }
    }
    func makeNSView(context:NSViewRepresentableContext<RecorderField>) -> Field {
        let field = Field()
        field.setAccessibilityElement(true)
        field.setAccessibilityRole(.group)
        field.setAccessibilityLabel("Record Quick Pause")
        field.setAccessibilityHelp("Press Control Shift Option and a letter, or Escape to cancel.")
        return field
    }
    func updateNSView(_ view:Field,context:NSViewRepresentableContext<RecorderField>) { view.receive = receive }
}

// Keep the button centered while the result and optional release link change.
struct UpdateControl: View {
    let checking: Bool
    let message: String
    let release: URL?
    let check: () -> Void
    var body: some View {
        VStack(spacing:6) {
            Button("Check for Updates",action:check)
                .disabled(checking)
                .help("Contact GitHub for the latest release")
                #if RENDER
                .background(UpdateButtonMarker())
                #endif
            HStack(spacing:8) {
                Text(checking ? "Checking…" : message)
                if let release { Link("View Release",destination:release) }
            }.font(.callout).frame(width:440,height:22)
        }
    }
}

#if RENDER
struct UpdateButtonMarker: NSViewRepresentable {
    final class Marker: NSView {}
    func makeNSView(context:NSViewRepresentableContext<UpdateButtonMarker>) -> Marker { Marker() }
    func updateNSView(_ view:Marker,context:NSViewRepresentableContext<UpdateButtonMarker>) {}
}
#endif
