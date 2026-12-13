import Foundation
import CoreGraphics

@main enum Tests {
    static var checks = 0
    static func check(_ condition: Bool, line: Int = #line) {
        checks += 1
        precondition(condition,"Check failed at line \(line)")
    }
    static func main() throws {
        var setup = Settings()
        func shouldRequest(_ trusted:Bool = false,_ last:String? = nil) -> Bool {
            AccessibilitySetup.shouldRequest(setup,trusted:trusted,build:"15",lastRequest:last)
        }
        check(!shouldRequest())
        setup.onboarded = true
        check(shouldRequest(false,"14"))
        check(!shouldRequest(false,"15"))
        check(!shouldRequest(true))
        setup.enabled = false
        check(!shouldRequest())
        setup.enabled = true
        setup.paused = true
        check(!shouldRequest())
        let page = "https://github.com/example/test/releases"
        for raw in [nil, page+"?query",page+"/latest","https://github.com.evil/example/test/releases",
                    "https://github.com/owner/../releases","http://github.com/owner/repo/releases"] {
            check(ReleaseSource(raw) == nil)
        }
        let source = ReleaseSource(page)!
        check(source.endpoint.absoluteString == "https://api.github.com/repos/example/test/releases/latest")
        let json = Data(#"{"tag_name":"v0.10.0"}"#.utf8)
        check(try source.newerTag(in:json,current:"0.5.0") == "v0.10.0")
        check(try source.newerTag(in:json,current:"0.10.0") == nil)
        check(try source.newerTag(in:json,current:"1.0.0") == nil)
        do {
            _ = try source.newerTag(in:Data(#"{"tag_name":"v1.0.0-beta"}"#.utf8),current:"0.5.0")
            check(false)
        } catch { check(true) }
        let previews = Data(#"[{"tag_name":"v0.6.0-preview.10","prerelease":true},{"tag_name":"v0.6.0-preview.2","prerelease":true},{"tag_name":"v9.0.0","draft":true,"prerelease":false},{"tag_name":"v0.8.0-beta","prerelease":true}]"#.utf8)
        check(try source.newerPreview(in:previews,current:"0.6.0",preview:2) == "v0.6.0-preview.10")
        check(try source.newerPreview(in:previews,current:"0.6.0",preview:10) == nil)
        let stable = Data(#"[{"tag_name":"v0.6.0","prerelease":false}]"#.utf8)
        check(try source.newerPreview(in:stable,current:"0.6.0",preview:2) == "v0.6.0")
        check(source.releases.absoluteString == "https://api.github.com/repos/example/test/releases")
        var s = Settings()
        check(s.spotlightKey == nil)
        s.spotlightKey = .either
        check(Settings.decode(try JSONEncoder().encode(s))?.spotlightKey == .either)
        s.restoreDefaults()
        check(s.spotlightKey == nil)
        var tap = SpotlightTap()
        func modifier(_ key:Int,_ pressed:Bool,_ ms:UInt64, _ side:SpotlightKey = .left,
                      flags:CGEventFlags = [], active:Int = 1, eligible:Bool = true,
                      source:Int64 = 0, hardware:Bool = false) -> Bool {
            let e = CGEvent(keyboardEventSource:nil,virtualKey:CGKeyCode(key),keyDown:pressed)!
            e.type = .flagsChanged
            e.flags = pressed ? flags.union(.maskCommand) : flags
            e.timestamp = ms * 1_000_000
            e.setIntegerValueField(.eventSourceUnixProcessID,value:source)
            return tap.changed(e,side:side,activation:active,eligible:eligible,hardwareDown:hardware)
        }
        for side in SpotlightKey.allCases {
            for key in [54,55] {
                check(!modifier(key,true,1,side))
                check(modifier(key,false,201,side) == (side == .either || (side == .left ? key == 55 : key == 54)))
                check(!modifier(key,false,202,side))
            }
        }
        for flag:CGEventFlags in [.maskControl,.maskAlternate,.maskShift,.maskSecondaryFn] {
            check(!modifier(55,true,1,flags:flag))
            check(!modifier(55,false,20))
        }
        check(!modifier(55,true,1) && !modifier(55,false,352))
        check(!modifier(55,true,1) && !modifier(55,false,28,active:2))
        check(!modifier(55,true,1) && !modifier(55,false,28,eligible:false))
        check(!modifier(55,true,1,eligible:false) && !modifier(55,false,28))
        check(!modifier(55,true,1,source:777) && !modifier(55,false,28))
        check(!modifier(55,true,1,source:777,hardware:true))
        check(modifier(55,false,28,source:777))
        check(!modifier(55,true,1,.either) && !modifier(54,true,10,.either) && !modifier(54,false,19,.either))
        check(!modifier(55,true,1))
        tap.cancel()
        check(!modifier(55,false,80))
        let editor = "com.apple.TextEdit"
        func plan(_ id:String = "com.apple.TextEdit",_ focus:Focus = .text) -> Plan {
            Plan(s,app:id,focus:focus)
        }
        check(Set(Rule.all.map(\.id)).count == Rule.all.count)
        for rule in Rule.all {
            let id = rule.group == .files ? Rule.finder : rule.group == .browser ? Rule.chrome : editor
            let context: Focus = rule.group == .files ? .selection : rule.group == .browser ? .other : .text
            check(plan(id,context).resolve(rule.input) == (rule.group == .system || !rule.enabled ? nil : rule.output))
            check(plan("com.apple.Terminal").resolve(rule.input) == nil)
            check(plan(editor,.protected).resolve(rule.input) == nil)
        }
        for id in Settings.exceptions { check(plan(id).resolve(Chord(8,1)) == nil) }
        check(plan("").resolve(Chord(8,1)) == nil)
        check(Plan(s,app:"game",focus:.other,game:true).resolve(Chord(8,1)) == nil)
        check(plan().resolve(Chord(8,8)) == nil)
        check(plan().resolve(Chord(8,3)) == nil)
        check(plan().resolve(Chord(16,1)) == .send(Chord(6,10)))
        check(plan().resolve(Chord(115,3)) == .send(Chord(126,10)))
        check(plan(editor,.unknown).resolve(Chord(115)) == nil)
        let matchStyle = Chord(9,3)
        check(plan().resolve(matchStyle) == .send(Chord(9,14)))
        check(plan(Rule.safari).resolve(matchStyle) == .send(Chord(9,14)))
        for browser in [Rule.chrome, Rule.firefox] {
            check(plan(browser).resolve(matchStyle) == .send(Chord(9,10)))
            check(plan(browser).resolve(Chord(9,1)) == .send(Chord(9,8)))
        }
        check(plan().resolve(Chord(7,1)) == .send(Chord(7,8)))
        check(plan(Rule.finder,.text).resolve(Chord(7,1)) == .send(Chord(7,8)))
        check(plan(Rule.finder,.text).resolve(matchStyle) == .send(Chord(9,14)))
        for focus in [Focus.unknown,.folder,.other,.protected] {
            check(plan(Rule.finder,focus).resolve(matchStyle) == nil)
            check(plan(Rule.finder,focus).resolve(Chord(7,1)) == nil)
        }
        check(plan(Rule.finder,.folder).resolve(Chord(9,1)) == .send(Chord(9,8)))
        check(plan(Rule.finder,.folder).resolve(Chord(9,12)) == nil)
        check(plan().resolve(Chord(9,10)) == nil)
        check(plan().resolve(Chord(9,14)) == nil)
        check(!plan().canRepeat(matchStyle))
        var customPaste = Settings()
        customPaste.global.enabled["editing.9.3"] = false
        check(Plan(customPaste,app:editor,focus:.text).resolve(matchStyle) == nil)
        check(Plan(customPaste,app:editor,focus:.text).resolve(Chord(9,1)) == .send(Chord(9,8)))
        customPaste.apps[editor] = Profile(mode:.custom,rules:Overrides(enabled:["editing.9.3":true],targets:["editing.9.3":Chord(9,10)]))
        let pasted = Settings.decode(try JSONEncoder().encode(customPaste))!
        check(Plan(pasted,app:editor,focus:.text).resolve(matchStyle) == .send(Chord(9,10)))
        check(plan(Rule.finder).resolve(Chord(117)) == nil)
        check(plan(Rule.finder,.selection).resolve(Chord(117)) == .send(Chord(51,8)))
        check(plan(Rule.finder,.selection).resolve(Chord(7,1)) == .send(Chord(8,8)))
        for id in Rule.browsers {
            check(plan(id).resolve(Chord(48,1)) == (id == Rule.chrome ? .send(Chord(124,12)) : nil))
            check(plan(id).resolve(Chord(48,3)) == (id == Rule.chrome ? .send(Chord(123,12)) : nil))
            check(plan(id).resolve(Chord(45,3)) == .send(Chord(id == Rule.firefox ? 35 : 45,10)))
            check(plan(id).resolve(Chord(96)) == .send(Chord(15,8)))
            check(plan(id).resolve(Chord(123,4)) == nil)
        }
        check(plan(Rule.safari).resolve(Chord(38,1)) == .send(Chord(37,12)))
        check(plan(Rule.firefox).resolve(Chord(4,1)) == .send(Chord(4,10)))
        check(plan(Rule.chrome).resolve(Chord(38,1)) == .send(Chord(38,10)))
        check(plan().resolve(Chord(114,1)) == .send(Chord(8,8)))
        check(plan().resolve(Chord(114,2)) == .send(Chord(9,8)))
        check(plan().resolve(Chord(117,2)) == .send(Chord(7,8)))
        check(plan(editor,.unknown).resolve(Chord(117,2)) == nil)
        check(plan(Rule.finder,.selection).resolve(Chord(117,2)) == nil)
        check(plan(Rule.finder,.selection).resolve(Chord(36,4)) == .send(Chord(34,8)))
        check(plan(Rule.finder,.folder).resolve(Chord(36,4)) == nil)
        check(plan(Rule.finder,.selection).fileCut == Chord(7,1))
        check(plan(Rule.finder,.selection).filePaste == Chord(9,1))
        check(plan(Rule.finder,.folder).moveHere == Chord(9,12))
        check(plan(Rule.finder,.text).fileCut == nil)
        check(plan(Rule.finder,.text).moveHere == nil)
        check(plan(Rule.finder,.unknown).moveHere == nil)
        var noPaste = Settings()
        noPaste.global.enabled["editing.9.1"] = false
        check(Plan(noPaste,app:Rule.finder,focus:.selection).fileCut == nil)
        var cut = FinderCut()
        cut.begin(count:10,now:0)
        cut.observe(count:10,files:true,now:0.01)
        check(!cut.pending)
        cut.observe(count:11,files:true,now:0.1)
        check(cut.pending && cut.consume(count:11,now:1))
        check(!cut.consume(count:11,now:2))
        for (count,files,time) in [(10,true,1.0),(11,false,0.1),(12,true,0.1),(11,true,0.7)] {
            cut.begin(count:10,now:0)
            cut.observe(count:count,files:files,now:time)
            check(!cut.tracking && !cut.consume(count:count,now:time))
        }
        for mode in 0...3 {
            cut.begin(count:10,now:0)
            cut.observe(count:11,files:true,now:0.1)
            if mode == 0 { cut.cancel() }
            if mode == 1 { cut.observe(count:12,files:true,now:1) }
            check(!cut.consume(count:mode == 2 ? 12 : 11,now:mode == 3 ? 121 : 1))
        }
        check(plan().resolve(s.emergency) == .pause)
        s.global.categories[Category.system.key] = true
        check(plan().resolve(Chord(37,8)) == .send(Chord(12,9)))
        check(plan().resolve(Chord(53,3)) == nil && plan().resolve(Chord(34,8)) == nil)
        s.global.enabled["system.53.3"] = true
        s.global.enabled["system.34.8"] = true
        check(plan().resolve(Chord(53,3)) == .activityMonitor)
        check(plan().resolve(Chord(34,8)) == .systemSettings)
        check(plan("com.apple.Terminal").resolve(Chord(53,3)) == nil)
        s.global.categories[Category.standard.key] = false
        s.global.enabled["editing.8.1"] = false
        check(plan().resolve(Chord(8,1)) == nil)
        var p = Profile(mode:.custom)
        p.rules.categories[Category.standard.key] = true
        p.rules.enabled["editing.8.1"] = true
        p.rules.targets["editing.8.1"] = Chord(8,10)
        s.apps[editor] = p
        check(plan().resolve(Chord(8,1)) == .send(Chord(8,10)))
        s.apps[editor]?.mode = .inherit
        check(plan().resolve(Chord(8,1)) == nil)
        func roundTrip() throws -> Settings? { Settings.decode(try JSONEncoder().encode(s)) }
        let decoded = try roundTrip()
        check(decoded?.apps[editor]?.rules.targets["editing.8.1"] == Chord(8,10))
        s.version = 99
        try check(roundTrip() == nil)
        s.version = 2
        s.global.targets["editing.8.1"] = Chord(999,8)
        try check(roundTrip() == nil)
        check(Settings.decode(Data("bad".utf8)) == nil)
        s = Settings()
        let active = plan()
        check(active.canRepeat(Chord(123,1)))
        check(!active.canRepeat(Chord(9,1)))
        check(!plan(Rule.finder,.selection).canRepeat(Chord(117)))
        check(Plan(Settings(),app:Rule.safari,focus:.other).resolve(Chord(15,3)) == .send(Chord(15,12)))
        s.paused = true
        check(plan().resolve(Chord(8,1)) == nil)
        s = Settings(enabled:false)
        let off = plan()
        check(off.resolve(Chord(8,1)) == nil)
        var engine = Engine()
        func event(_ key:Int,_ down:Bool = true) -> CGEvent {
            let e = CGEvent(keyboardEventSource:nil,virtualKey:CGKeyCode(key),keyDown:down)!
            e.flags = [.maskControl,.maskAlphaShift]
            e.setIntegerValueField(.eventSourceUnixProcessID,value:0)
            return e
        }
        let c = event(8), v = event(9), up = event(8,false)
        let copy = Action.send(Chord(8,8))
        check(engine.handle(c,down:true,resolve:active.resolve) == copy)
        check(engine.handle(v,down:true,resolve:active.resolve) == .send(Chord(9,8)))
        c.setIntegerValueField(.keyboardEventAutorepeat,value:1)
        check(engine.handle(c,down:true,resolve:active.resolve) == copy)
        check(engine.handle(c,down:true,activation:1,resolve:active.resolve) == .suppress)
        up.flags = []
        check(engine.handle(up,down:false,resolve:off.resolve) == copy)
        check(engine.handle(up,down:false,resolve:active.resolve) == nil)
        check(engine.handle(c,down:true,resolve:active.resolve) == nil)
        Engine.translate(v,to:Chord(9,8))
        check(v.flags.contains(.maskAlphaShift) && !v.flags.contains(.maskControl))
        check(engine.handle(v,down:true,resolve:active.resolve) == nil)
        engine.reset()
        check(!engine.hasHeld)
        for query in ["Ctrl+C","control c","⌃C"] { check(Chord.normalized(query) == "ctrlc") }
        check(Chord.normalized("⌘C") == Chord.normalized("Command+C"))
        check(Chord(6,3).windows == "Ctrl+Shift+Z")
        check(Settings.acceptsPause(Chord(0,7)))
        check(!Settings.acceptsPause(Chord(0,8)))
        check(!Settings.acceptsPause(Chord(51,7)))
        check(!Settings.acceptsPause(Chord(35,1)))
        check(!ShortcutQuery("Ctrl+C").matches(Chord(12,9)))
        check(ShortcutQuery("Ctrl+C").matches(Chord(8,1)))
        func search(_ name:String) -> [String] {
            let query = ShortcutQuery(name)
            return Rule.all.filter { $0.matches(query,app:nil,global:Overrides(),local:Overrides()) }.map(\.title)
        }
        for (query,title) in [("Ctrl+C","Copy"),("Ctrl+-","Zoom out"),("ctrl+minus","Zoom out"),
            ("Ctrl+Left","Move to previous word"),("Alt+Right","Browser forward"),
            ("Win+Shift+S","Region to clipboard"),("shift win s","Region to clipboard"),
            ("Cmd+Shift+Z","Redo"),("Ctrl+Backspace","Delete previous word"),
            ("Ctrl+Plus","Zoom in (+)"),("ctrl++","Zoom in (+)"),("Ctrl+Shift","Alternative redo"),
            ("control shift left arrow","Select to previous word"),("⌃→","Move to next word")] {
            check(search(query).contains(title))
        }
        check(search("plain text").contains("Paste and Match Style"))
        check(search("task manager").contains("Activity Monitor"))
        check(search("incognito").contains("New private window"))
        check(search("Alt+Enter").contains("Get Info"))
        check(search("Ctrl+Ins").contains("Copy (Insert)"))
        check(search("Ctrl+Shift+Escape").contains("Activity Monitor"))
        check(search("Ctrl++").count == 2)
        check(search("Ctrl+C") == ["Copy"])
        check(search("ctrl+left").count == 1)
        check(search("Ctrl+Shift+Z") == ["Alternative redo"])
        let quit = Rule.all.first { $0.title == "Quit" }!
        check(!quit.editable && !quit.enabled)
        s = Settings()
        s.global.enabled[quit.id] = true
        s.global.targets[quit.id] = Chord(8,8)
        let retired = try roundTrip()!
        check(retired.global.targets[quit.id] == nil && retired.global.enabled[quit.id] == false)
        var cadence = FocusCadence()
        for _ in 0..<3 {
            check(cadence.fast(finder:false,observed:false,local:false))
            cadence.record(.unknown)
        }
        check(!cadence.fast(finder:false,observed:false,local:false))
        check(cadence.fast(finder:true,observed:true,local:false))
        check(cadence.fast(finder:true,observed:false,local:false))
        cadence.record(.text)
        check(cadence.fast(finder:false,observed:false,local:false))
        check(!cadence.fast(finder:false,observed:true,local:false))
        check(!cadence.fast(finder:false,observed:false,local:true))
        var retry = ObserverRetry()
        check(retry.ready(at:0))
        retry.failed(at:1)
        check(!retry.ready(at:1.9) && retry.ready(at:2))
        retry.failed(at:2)
        check(!retry.ready(at:3) && retry.ready(at:4))
        for i in 1...8 { retry.failed(at:Double(i)) }
        check(!retry.ready(at:37) && retry.ready(at:38))
        for key in [123,124] {
            let arrow = event(key)
            let word = Action.send(Chord(key,4))
            check(engine.handle(arrow,down:true,resolve:active.resolve) == word)
            arrow.setIntegerValueField(.keyboardEventAutorepeat,value:1)
            func held(_ mods:Int, _ activation:Int = 0) -> Action? {
                arrow.flags = Chord(key,mods).flags
                return engine.handle(arrow,down:true,activation:activation,repeatAction:active.repeated,resolve:active.resolve)
            }
            check(held(3) == .send(Chord(key,6)))
            check(held(1) == word)
            check(held(0) == nil && held(2) == nil)
            check(held(8) == .suppress)
            check(held(3,1) == .suppress)
            check(engine.handle(event(key,false),down:false,resolve:off.resolve) == word)
        }
        check(active.repeated(Chord(115),Chord(115,1),.send(Chord(123,8))) == .suppress)
        check(active.repeated(Chord(8,1),Chord(8,1),copy) == .suppress)
        check(off.repeated(Chord(123,1),Chord(123),.send(Chord(123,4))) == .suppress)
        let copyID = "editing.8.1"
        var profile = Profile(mode:.inherit,rules:Overrides(enabled:[copyID:false]))
        profile.toggle()
        check(profile.mode == .disabled)
        profile.toggle()
        check(profile.mode == .inherit && profile.rules.enabled[copyID] == false)
        profile.select(.custom)
        profile.select(.inherit)
        profile.select(.disabled)
        profile.toggle()
        check(profile.mode == .inherit)
        profile.select(.custom)
        profile.select(.disabled)
        profile.toggle()
        check(profile.mode == .custom)
        profile.mode = .custom
        profile.toggle()
        profile.toggle()
        check(profile.mode == .custom)
        s = Settings()
        check(plan(Rule.finder,.folder).resolve(Chord(45,3)) == .send(Chord(45,10)))
        for key in [120,117,36,76] { check(plan(Rule.finder,.folder).resolve(Chord(key)) == nil) }
        check(plan(Rule.finder,.unknown).resolve(Chord(45,3)) == nil)
        for rule in Rule.all where rule.editable {
            check(!rule.accepts(Chord(51,12)))
            check(!rule.accepts(Chord(12,8)))
            check(!rule.accepts(Chord(51,14)))
        }
        s.global.targets["text.123.1"] = Chord(12,8)
        check(!s.global.valid())
        check(plan().resolve(Chord(123,1)) == .send(Chord(123,4)))
        s.global.targets["text.123.1"] = Chord(8,8)
        check(!plan().canRepeat(Chord(123,1)))
        s = Settings()
        s.version = 1
        s.global.categories["Editing"] = true
        s.global.enabled = ["Copy":false,"Old name":true]
        s.global.targets = ["Downloads":Chord(38,10),"Cut":Chord(51,12)]
        s.apps[editor] = Profile(mode:.custom,rules:Overrides(targets:["Paste":Chord(9,10)]))
        let migration = try roundTrip()
        check(migration?.version == 2)
        s = migration!
        check(plan().resolve(Chord(8,1)) == nil)
        check(plan().resolve(Chord(9,1)) == .send(Chord(9,10)))
        check(plan(Rule.safari).resolve(Chord(38,1)) == .send(Chord(37,12)))
        check(plan(Rule.finder,.selection).resolve(Chord(7,1)) == .send(Chord(8,8)))
        check(s.global.targets.isEmpty)
        try check(roundTrip() != nil)
        var recovery = Recovery()
        for time in [0.0,65,135] { recovery.record(at:time) }
        check(!recovery.blocked)
        recovery.record(at:136)
        recovery.record(at:137)
        check(recovery.blocked)
        recovery.record(at:250)
        check(recovery.blocked)
        for browser in Rule.browsers {
            let r = Rule.all.first { $0.title == "Downloads" }!
            var custom = Overrides()
            custom.targets[r.id] = Chord(45,10)
            check(r.destination(app:browser,global:custom) == .send(Chord(45,10)))
            custom.reset(r)
            check(r.destination(app:browser,global:custom) == activeBrowserDefault(browser,r))
        }
        func activeBrowserDefault(_ app:String,_ rule:Rule) -> Action {
            rule.variants[app].map(Action.send) ?? rule.output
        }
        var restore = Settings(enabled:false,paused:true,showIcon:false,onboarded:true,emergency:Chord(0,7))
        restore.global.enabled[copyID] = false
        restore.apps = [editor:profile,"com.apple.Terminal":Profile(mode:.custom)]
        restore.restoreProfile("com.apple.Terminal")
        check(restore.profile("com.apple.Terminal").mode == .disabled)
        check(restore.apps[editor] != nil && restore.global.enabled[copyID] == false)
        check(!restore.enabled && restore.paused && !restore.showIcon)
        restore.restoreDefaults()
        check(restore.onboarded && restore.enabled && !restore.paused && restore.showIcon)
        check(restore.apps.isEmpty && restore.global.isEmpty)
        check(restore.emergency == Settings().emergency)
        check(Plan(restore,app:editor,focus:.text).resolve(Chord(8,1)) == copy)
        let startDate = Date(timeIntervalSinceReferenceDate:123456)
        for (option,seconds) in [(PauseLength.fiveMinutes,300),(.fifteenMinutes,900),(.oneHour,3600)] {
            var timed = Settings()
            timed.beginPause(option,now:startDate)
            let deadline = startDate.addingTimeInterval(TimeInterval(seconds))
            check(timed.paused && timed.pauseUntil == deadline)
            check(Plan(timed,app:editor,focus:.text).resolve(Chord(8,1)) == nil)
            let data = try JSONEncoder().encode(timed)
            let before = Settings.decode(data,now:deadline.addingTimeInterval(-1))
            check(before?.paused == true && before?.pauseUntil == deadline)
            let after = Settings.decode(data,now:deadline.addingTimeInterval(3600))
            check(after?.paused == false && after?.pauseUntil == nil)
            check(!timed.expirePause(now:deadline.addingTimeInterval(-0.1)))
            check(timed.expirePause(now:deadline))
            check(!timed.expirePause(now:deadline))
            check(Plan(timed,app:editor,focus:.text).resolve(Chord(8,1)) == copy)
            timed.beginPause(option,now:startDate)
            timed.resume()
            check(!timed.paused && timed.pauseUntil == nil && !timed.expirePause(now:deadline))
            timed.beginPause(option,now:startDate)
            timed.beginPause(.manual,now:startDate.addingTimeInterval(1))
            check(timed.paused && timed.pauseUntil == nil && !timed.expirePause(now:deadline))
            let manual = Settings.decode(try JSONEncoder().encode(timed),now:deadline.addingTimeInterval(86400))
            check(manual?.paused == true && manual?.pauseUntil == nil)
            timed.beginPause(option,now:startDate)
            timed.restoreDefaults()
            check(!timed.paused && timed.pauseUntil == nil)
        }
        var manualPause = Settings(paused:true)
        manualPause.setEnabled(false)
        let restored = Settings.decode(try JSONEncoder().encode(manualPause))
        check(restored?.paused == true && restored?.enabled == false)
        manualPause.setEnabled(true)
        check(manualPause.paused)
        manualPause.resume()
        check(!manualPause.paused)
        var older = Settings(paused:true)
        let oldData = try JSONEncoder().encode(older)
        check(Settings.decode(oldData)?.paused == true)
        older.beginPause(.fiveMinutes,now:startDate)
        older.enabled = false
        let disabled = Settings.decode(try JSONEncoder().encode(older),now:startDate)
        check(disabled?.enabled == false && disabled?.pauseUntil == nil)
        print("\(checks) checks passed")
        let down = event(8)
        var samples = [UInt64]()
        for _ in 0..<20000 {
            down.setIntegerValueField(.eventSourceUserData,value:0)
            down.flags = .maskControl
            let begin = DispatchTime.now().uptimeNanoseconds
            if case .send(let chord) = engine.handle(down,down:true,resolve:active.resolve) {
                Engine.translate(down,to:chord)
            }
            samples.append(DispatchTime.now().uptimeNanoseconds - begin)
            _ = engine.handle(up,down:false,resolve:active.resolve)
        }
        samples.sort()
        print("Synthetic match + rewrite p99: \(samples[19800]) ns")
        down.setIntegerValueField(.eventSourceUserData,value:0)
        down.flags = .maskControl
        let start = DispatchTime.now().uptimeNanoseconds
        let n = 500_000
        for _ in 0..<n {
            precondition(engine.handle(down,down:true,resolve:active.resolve) == copy)
            precondition(engine.handle(up,down:false,resolve:active.resolve) == copy)
        }
        let elapsed = DispatchTime.now().uptimeNanoseconds - start
        print("Mean synthetic event match + tracking: \(elapsed / UInt64(n*2)) ns/event")
    }
}
