import Foundation

enum Category: String, Codable, CaseIterable {
    case standard = "Editing", text = "Text navigation", browser = "Browser", files = "Finder", system = "Windows system"
}
extension Category {
    var key: String {
        switch self {
        case .standard: return "editing"
        case .text: return "text"
        case .browser: return "browser"
        case .files: return "finder"
        case .system: return "system"
        }
    }
}
enum Focus { case unknown, text, other, folder, selection, protected }
enum Mode: String, Codable, CaseIterable { case inherit = "Inherit", disabled = "Disabled", custom = "Custom" }

struct Rule: Identifiable {
    let title: String
    // Inputs are fixed. Persistence never depends on the displayed shortcut name.
    var id: String { "\(group.key).\(input.key).\(input.mods)" }
    var editable: Bool { group != .files && group != .system && input != Chord(12,1) }
    var isFileCut: Bool { group == .files && input == Chord(7,1) }
    var requiresSelection: Bool { isFileCut || (group == .files && [120,117,36,76].contains(input.key)) }
    var aliases: [String] {
        switch id {
        case "editing.9.3": return ["plain text","paste without formatting","unformatted paste"]
        case "finder.7.1": return ["cut files","move files","move item here"]
        case "finder.36.4": return ["properties","file info"]
        case "browser.45.3": return ["incognito","inprivate","private browsing"]
        case "browser.96.0", "browser.15.1": return ["refresh"]
        case "system.53.3": return ["task manager","processes"]
        case "system.34.8": return ["preferences","control panel"]
        default: return []
        }
    }

    static let inputOnly: Set<Int> = [48,53,96,114]
    func accepts(_ c: Chord) -> Bool {
        guard editable, Chord.names[c.key] != nil, Settings.allowedMods.contains(c.mods) else { return false }
        // Prevent alternate paths to Quit, locking, Trash, Delete Immediately and Empty Trash.
        if Self.inputOnly.contains(c.key) { return false }
        if c.key == 12 && c.mods & 8 != 0 { return false }
        if [51,117].contains(c.key) { return group == .text && c.mods == 4 }
        return true
    }
    func destination(app: String?, global: Overrides, local: Overrides = Overrides()) -> Action {
        if let c = local.targets[id] ?? global.targets[id], accepts(c) { return .send(c) }
        if let app, let variant = variants[app] { return .send(variant) }
        return output
    }
    func matches(_ query: ShortcutQuery, app: String?, global: Overrides, local: Overrides) -> Bool {
        guard applies(to:app) else { return false }
        if query.empty || query.matches(input) { return true }
        if !query.text.isEmpty && (Chord.normalized(title).contains(query.text) ||
                                   Chord.normalized(group.rawValue).contains(query.text) ||
                                   (query.key != "+" && aliases.contains { Chord.normalized($0).contains(query.text) })) { return true }
        if case .send(let chord) = destination(app:app,global:global,local:local) {
            return query.matches(chord)
        }
        return false
    }
    func applies(to app: String?) -> Bool {
        guard let app else { return true }
        switch group {
        case .files: return app == Self.finder
        case .browser: return Self.browsers.contains(app)
        case .text: return app != Self.finder
        default: return true
        }
    }
    let group: Category
    let input: Chord
    let output: Action
    let enabled: Bool
    let variants: [String: Chord]

    static let finder = "com.apple.finder"
    static let safari = "com.apple.Safari", chrome = "com.google.Chrome", firefox = "org.mozilla.firefox"
    static let browsers = [safari, chrome, firefox]
    static let all: [Rule] = {
        var rules: [Rule] = []
        func add(_ group: Category, _ name: String, _ key: Int, _ mods: Int, _ target: Int?,
                 _ flags: Int, enabled: Bool = true, variants: [String:Chord] = [:]) {
            rules.append(Rule(title:name,group:group,input:Chord(key,mods),
                              output:target.map { .send(Chord($0,flags)) } ?? .finder,
                              enabled:enabled,variants:variants))
        }
        for (key,name) in [(8,"Copy"),(9,"Paste"),(7,"Cut"),(0,"Select all"),(6,"Undo"),(1,"Save"),
                           (3,"Find"),(45,"New"),(31,"Open"),(35,"Print"),(13,"Close"),(12,"Quit")] {
            add(.standard,name,key,1,key,8,enabled:key != 12)
        }
        // Let the destination app paste using its own formatting rules.
        add(.standard,"Paste and Match Style",9,3,9,14,
            variants:[chrome:Chord(9,10),firefox:Chord(9,10)])
        add(.standard,"Copy (Insert)",114,1,8,8)
        add(.standard,"Paste (Insert)",114,2,9,8)
        add(.standard,"Cut text (Delete)",117,2,7,8)
        add(.standard,"Redo",16,1,6,10)
        add(.standard,"Alternative redo",6,3,6,10)
        add(.standard,"Save as",1,3,1,10)
        for shift in [0,2] {
            let prefix = shift == 0 ? "Move to " : "Select to "
            for (key,mods,out,flags,name) in [(115,0,123,8,"line start"),(119,0,124,8,"line end"),
                (123,1,123,4,"previous word"),(124,1,124,4,"next word"),
                (115,1,126,8,"document start"),(119,1,125,8,"document end")] {
                add(.text,prefix+name,key,mods+shift,out,flags+shift)
            }
        }
        add(.text,"Delete previous word",51,1,51,4)
        add(.text,"Delete next word",117,1,117,4)
        for (key,name) in [(17,"New tab"),(37,"Address bar"),(15,"Reload"),(2,"Bookmark"),
                           (24,"Zoom in"),(27,"Zoom out"),(29,"Reset zoom")] {
            add(.browser,name,key,1,key,8)
        }
        add(.browser,"New private window",45,3,45,10,variants:[firefox:Chord(35,10)])
        add(.browser,"Refresh page",96,0,15,8)
        // Safari and Firefox implement Control-Tab natively, including Firefox MRU.
        add(.browser,"Next tab",48,1,124,12,variants:[safari:Chord(48,1),firefox:Chord(48,1)])
        add(.browser,"Previous tab",48,3,123,12,variants:[safari:Chord(48,3),firefox:Chord(48,3)])
        add(.browser,"Zoom in (+)",24,3,24,10)
        add(.browser,"Reopen tab",17,3,17,10)
        add(.browser,"Reload without cache",15,3,15,10,variants:[safari:Chord(15,12)])
        add(.browser,"Downloads",38,1,38,10,variants:[safari:Chord(37,12),firefox:Chord(38,8)])
        add(.browser,"History",4,1,16,8,variants:[firefox:Chord(4,10)])
        for key in [18,19,20,21,23,22,26,28,25] {
            add(.browser,"Tab "+Chord.names[key]!,key,1,key,8)
        }
        for group in [Category.browser,.files] {
            add(group,group.rawValue+" back",123,4,33,8)
            add(group,group.rawValue+" forward",124,4,30,8)
        }
        add(.files,"Cut files",7,1,8,8)
        add(.files,"Get Info",36,4,34,8)
        add(.files,"Rename",120,0,36,0)
        add(.files,"Move to Trash",117,0,51,8)
        add(.files,"Open selection",36,0,31,8)
        add(.files,"Open selection (keypad)",76,0,31,8)
        add(.files,"Parent folder",126,4,126,8)
        add(.files,"New folder",45,3,45,10)
        add(.system,"Open Finder",14,8,nil,0)
        add(.system,"Lock Mac",37,8,12,9)
        add(.system,"Show desktop",2,8,103,0)
        add(.system,"Region to clipboard",1,10,21,11)
        add(.system,"Screen to clipboard (F14)",107,0,20,11,enabled:false)
        rules.append(Rule(title:"Activity Monitor",group:.system,input:Chord(53,3),
                          output:.activityMonitor,enabled:false,variants:[:]))
        rules.append(Rule(title:"System Settings",group:.system,input:Chord(34,8),
                          output:.systemSettings,enabled:false,variants:[:]))
        return rules
    }()
}

struct Overrides: Codable {
    var categories: [String:Bool] = [:]
    var enabled: [String:Bool] = [:]
    var targets: [String:Chord] = [:]
    mutating func retireQuitTarget() {
        let id = "editing.12.1"
        if targets.removeValue(forKey:id) != nil { enabled[id] = false }
    }
    mutating func migrate(global: Bool = false) {
        if targets["Quit"] != nil { enabled["Quit"] = false }
        let groups = Dictionary(uniqueKeysWithValues:Category.allCases.map { ($0.rawValue,$0.key) })
        let names = Dictionary(uniqueKeysWithValues:Rule.all.map { ($0.title,$0) })
        categories = Dictionary(uniqueKeysWithValues:categories.compactMap { label,value in
            groups[label].map { ($0,value) }
        })
        enabled = Dictionary(uniqueKeysWithValues:enabled.compactMap { label,value in
            names[label].map { ($0.id,value) }
        })
        targets = Dictionary(uniqueKeysWithValues:targets.compactMap { label,c in
            guard let rule = names[label], rule.accepts(c) else { return nil }
            // v1 wrote the displayed Chrome value even when Save made no change.
            if global && !rule.variants.isEmpty && rule.output == .send(c) { return nil }
            return (rule.id,c)
        })
    }
    func valid() -> Bool {
        let ids = Set(Rule.all.map(\.id))
        return Set(categories.keys).isSubset(of: Category.allCases.map(\.key))
            && Set(enabled.keys).isSubset(of: ids)
            && targets.allSatisfy { id,c in Rule.all.contains { $0.id == id && $0.accepts(c) } }
    }
    var isEmpty: Bool { categories.isEmpty && enabled.isEmpty && targets.isEmpty }
    mutating func reset(_ rule: Rule) {
        enabled[rule.id] = nil
        targets[rule.id] = nil
    }
}

struct Profile: Codable {
    var mode = Mode.inherit
    var rules = Overrides()
    var resumeMode: Mode?
    mutating func select(_ next: Mode) {
        guard next != mode else { return }
        resumeMode = next == .disabled ? mode : nil
        mode = next
    }
    mutating func toggle() {
        select(mode == .disabled ? (resumeMode == .custom ? .custom : .inherit) : .disabled)
    }
}
enum PauseLength: Int, CaseIterable {
    case manual = 0, fiveMinutes = 300, fifteenMinutes = 900, oneHour = 3600
    var title: String {
        switch self {
        case .manual: return "Until Resumed"
        case .fiveMinutes: return "For 5 Minutes"
        case .fifteenMinutes: return "For 15 Minutes"
        case .oneHour: return "For 1 Hour"
        }
    }
}
struct Settings: Codable {
    var version = 2
    var enabled = true
    var paused = false
    private(set) var pauseUntil: Date?

    mutating func beginPause(_ length:PauseLength = .manual, now:Date = Date()) {
        paused = true
        pauseUntil = length == .manual ? nil : now.addingTimeInterval(TimeInterval(length.rawValue))
    }
    mutating func setEnabled(_ value:Bool) {
        enabled = value
        // Disabling cancels the timer, never an explicit manual pause.
        if !value && pauseUntil != nil { resume() }
    }
    mutating func resume() {
        paused = false
        pauseUntil = nil
    }
    @discardableResult mutating func expirePause(now:Date = Date()) -> Bool {
        guard paused, let pauseUntil, pauseUntil <= now else { return false }
        resume()
        return true
    }
    var showIcon = true
    var onboarded = false
    var emergency = Chord(35,7)
    var spotlightKey: SpotlightKey?
    var global = Overrides()
    var apps: [String:Profile] = [:]
    static let allowedMods = [8,10,12,14,4,6,9,11]
    mutating func restoreDefaults() {
        self = Settings(onboarded:onboarded)
    }
    mutating func restoreProfile(_ id:String) {
        apps[id] = nil
    }
    static func acceptsPause(_ chord: Chord) -> Bool {
        // Saved bindings are physical. French M occupies the US semicolon key.
        chord.mods == 7 && (chord.key == 41 || Chord.names[chord.key].map { $0.count == 1 && $0.first!.isLetter } == true)
    }
    static let exceptions = [
        "com.apple.Terminal","com.googlecode.iterm2","dev.warp.Warp-Stable","dev.warp.Warp-Preview",
        "com.mitchellh.ghostty","net.kovidgoyal.kitty","org.alacritty","org.wezfurlong.wezterm",
        "co.zeit.hyper","com.microsoft.VSCode","com.microsoft.VSCodeInsiders","com.todesktop.230313mzl4w4u92",
        "com.apple.dt.Xcode","com.microsoft.rdc.macos","com.microsoft.rdc.mac","com.apple.ScreenSharing",
        "com.parallels.desktop.console","com.vmware.fusion","org.virtualbox.app.VirtualBoxVM",
        "com.utmapp.UTM","com.valvesoftware.steam","com.teamviewer.TeamViewer","com.anydesk.Anydesk"]
    static func protectedByDefault(_ id: String) -> Bool {
        exceptions.contains(id) || id.hasPrefix("com.jetbrains.") || id.hasPrefix("com.parallels.")
            || id.hasPrefix("com.vmware.") || id.hasPrefix("com.microsoft.rdc.")
    }
    func profile(_ id: String, game: Bool = false) -> Profile {
        apps[id] ?? Profile(mode: game || Self.protectedByDefault(id) ? .disabled : .inherit)
    }
    static func decode(_ data: Data, now:Date = Date()) -> Settings? {
        guard var s = try? JSONDecoder().decode(Self.self,from:data) else { return nil }
        if s.version == 1 {
            s.global.migrate(global:true)
            for id in s.apps.keys { s.apps[id]?.rules.migrate() }
            s.version = 2
        }
        // 0.4.1 allowed a custom destination for Quit. Retire that output
        // without turning a user's alternate action into an unexpected quit.
        if s.version == 2 {
            s.global.retireQuitTarget()
            for id in s.apps.keys { s.apps[id]?.rules.retireQuitTarget() }
        }
        guard s.version == 2, acceptsPause(s.emergency), s.global.valid(),
              s.apps.allSatisfy({ !$0.key.isEmpty && $0.value.rules.valid() }) else { return nil }
        if !s.paused || (!s.enabled && s.pauseUntil != nil) { s.resume() }
        s.expirePause(now:now)
        return s
    }
}

// Compile only on context or settings changes. The tap performs a dictionary lookup.
struct Plan {
    private var actions: [Chord:Action] = [:]
    private var repeatable = Set<Chord>()
    let emergency: Chord?
    private(set) var fileCut: Chord?
    private(set) var filePaste: Chord?
    private(set) var moveHere: Chord?
    init(_ s: Settings, app: String, focus: Focus, game: Bool = false, layout:KeyLayout = .us) {
        let p = s.profile(app,game:game)
        guard s.enabled, !s.paused, !app.isEmpty, focus != .protected,
              p.mode != .disabled, app != "com.apple.loginwindow" else { emergency = nil; return }
        emergency = s.emergency
        let local = p.mode == .custom ? p.rules : Overrides()
        var collisions = Set<Chord>()
        for rule in Rule.all {
            let group = rule.group.key
            guard local.categories[group] ?? s.global.categories[group] ?? (rule.group != .system),
                  local.enabled[rule.id] ?? s.global.enabled[rule.id] ?? rule.enabled else { continue }
            switch rule.group {
            case .standard:
                if rule.input == Chord(117,2) && focus != .text { continue }
                if app == Rule.finder && focus != .text &&
                    (rule.input == Chord(7,1) || rule.input == Chord(9,3)) { continue }
            case .text:
                guard focus == .text && app != Rule.finder else { continue }
            case .browser:
                guard Rule.browsers.contains(app) else { continue }
                if rule.input.mods == 4 && focus != .other { continue }
            case .files:
                guard app == Rule.finder, focus == .selection || (focus == .folder && !rule.requiresSelection) else { continue }
            case .system: break
            }
            guard let input = layout.resolve(rule.input), input != emergency,
                  let action = layout.output(rule,app:app,global:s.global,local:local) else { continue }
            if rule.group == .browser && input.key == 48 && action == .send(input) { continue }
            if rule.isFileCut { fileCut = input }
            if actions[input] != nil { collisions.insert(input) }
            if rule.group == .text && action == rule.output { repeatable.insert(input) }
            actions[input] = action
        }
        for input in collisions {
            actions[input] = nil
            repeatable.remove(input)
        }
        if app == Rule.finder, focus == .folder || focus == .selection,
           let paste = layout.resolve(Chord(9,1)), let native = layout.resolve(Chord(9,8)),
           actions[paste] == .send(native), let move = layout.resolve(Chord(9,12)) {
            filePaste = paste
            moveHere = move
        } else if let cut = fileCut {
            actions[cut] = nil
            fileCut = nil
        }
    }
    // A held navigation key may change modifiers, never its physical output key.
    // Recheck both mappings to exclude custom actions and stale contexts.
    func repeated(_ original:Chord, _ current:Chord, _ action:Action) -> Action? {
        guard original.key == current.key, canRepeat(original), resolve(original) == action,
              case .send(let start) = action else { return .suppress }
        if canRepeat(current), case .send(let next) = resolve(current), next.key == start.key {
            return .send(next)
        }
        if [123,124].contains(original.key), current.mods == 0 || current.mods == 2 {
            return nil
        }
        return .suppress
    }
    func canRepeat(_ input: Chord) -> Bool { repeatable.contains(input) }
    func resolve(_ input: Chord) -> Action? { input == emergency ? .pause : actions[input] }
}


// Count a burst of interruptions. Once tripped, only an explicit retry resets it.
struct Recovery {
    private var times: [TimeInterval] = []
    var blocked: Bool { times.count >= 3 }
    mutating func record(at time: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard !blocked else { return }
        times.removeAll { time - $0 >= 60 }
        times.append(time)
    }
}


struct ObserverRetry {
    private var delay: TimeInterval = 1
    private var next: TimeInterval = 0
    mutating func failed(at now: TimeInterval) {
        next = now + delay
        delay = min(30, delay * 2)
    }
    func ready(at now: TimeInterval) -> Bool { now >= next }
}

// Only reduce polling after repeated unanswered focus queries. Never widen
// the freshness window, and never back off a Finder selection check.
struct FocusCadence {
    private var misses = 0
    mutating func record(_ focus:Focus) {
        misses = focus == .unknown ? min(3,misses+1) : 0
    }
    func fast(finder:Bool, observed:Bool, local:Bool) -> Bool {
        finder || (!local && !observed && misses < 3)
    }
}

// A new ad-hoc build may need its own macOS approval. Never prompt on a timer.
enum AccessibilitySetup {
    static func shouldRequest(_ settings: Settings, trusted: Bool,
                              build: String, lastRequest: String?) -> Bool {
        settings.onboarded && settings.enabled && !settings.paused &&
            !trusted && !build.isEmpty && lastRequest != build
    }
}
