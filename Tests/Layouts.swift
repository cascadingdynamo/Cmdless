import Carbon
import Foundation

@main enum LayoutTests {
    static var count = 0
    static func check(_ ok:Bool,line:Int = #line) {
        precondition(ok,"Layout regression at line \(line)")
        count += 1
    }
    static func main() throws {
        let sources = TISCreateInputSourceList(nil,true).takeRetainedValue() as! [TISInputSource]
        func layout(_ suffix:String,_ mode:LayoutMode = .automatic,keyboard:UInt32 = 40) -> KeyLayout {
            let source = sources.first { item in
                let id:String? = KeyLayout.property(item,kTISPropertyInputSourceID)
                return id == "com.apple.keylayout."+suffix
            }!
            let layout = KeyLayout.read(source,mode:mode,keyboard:keyboard)
            check(layout.known && !layout.base.isEmpty)
            return layout
        }
        let editor = "com.apple.TextEdit"
        let defaults = Settings()
        func plan(_ layout:KeyLayout,_ app:String = "com.apple.TextEdit",_ focus:Focus = .text) -> Plan {
            Plan(defaults,app:app,focus:focus,layout:layout)
        }
        check(LayoutMode.initial(nil,upgrading:true) == .physical)
        check(LayoutMode.initial(nil,upgrading:false) == .automatic)
        check(LayoutMode.initial("Automatic",upgrading:true) == .automatic)
        // Carbon identifies the two fixture types. No system source is changed.
        check(KBGetLayoutType(40) == UInt32(kKeyboardANSI))
        check(KBGetLayoutType(41) == UInt32(kKeyboardISO))
        for name in ["US","ABC","British","German","French"] {
            let ansi = layout(name,keyboard:40), iso = layout(name,keyboard:41)
            check(ansi.hardware == "ANSI" && iso.hardware == "ISO")
            check(ansi.base[kVK_ISO_Section] == nil && ansi.shifted[kVK_ISO_Section] == nil)
            check(iso.base[kVK_ISO_Section] != nil || iso.shifted[kVK_ISO_Section] != nil)
            check(plan(iso).resolve(Chord(kVK_ISO_Section,1)) == nil)
            check(plan(iso).resolve(Chord(kVK_ANSI_Grave,1)) == nil)
            for rule in Rule.all {
                check(ansi.resolve(rule.input) == iso.resolve(rule.input))
                check(ansi.output(rule,app:nil,global:Overrides(),local:Overrides()) ==
                      iso.output(rule,app:nil,global:Overrides(),local:Overrides()))
            }
        }
        let baseline = [layout("US"),layout("ABC"),layout("British")]
        for current in baseline {
            for rule in Rule.all {
                check(current.resolve(rule.input) == rule.input)
                check(current.output(rule,app:nil,global:Overrides(),local:Overrides()) == rule.output)
            }
        }
        let de = layout("German"), fr = layout("French")
        check(fr.acceptsPauseRecording(Chord(41,7)))
        check(!fr.acceptsPauseRecording(Chord(46,7)))
        check(!baseline[0].acceptsPauseRecording(Chord(41,7)))
        var savedPause = Settings()
        savedPause.emergency = Chord(41,7)
        let saved = Settings.decode(try JSONEncoder().encode(savedPause))
        check(saved?.emergency == savedPause.emergency)
        check(plan(de).resolve(Chord(16,1)) == .send(Chord(16,8)))
        check(plan(de).resolve(Chord(6,1)) == .send(Chord(16,10)))
        check(plan(de).resolve(Chord(16,3)) == .send(Chord(16,10)))
        check(de.label(Chord(16,1),windows:true) == "Ctrl+Z")
        check(plan(fr).resolve(Chord(12,1)) == .send(Chord(12,8)))
        check(plan(fr).resolve(Chord(0,1)) == nil)
        check(plan(fr).resolve(Chord(13,1)) == .send(Chord(13,8)))
        check(plan(fr).resolve(Chord(6,1)) == .send(Chord(6,8)))
        check(plan(fr,Rule.chrome,.other).resolve(Chord(18,3)) == .send(Chord(18,10)))
        check(plan(fr,Rule.chrome,.other).resolve(Chord(18,1)) == nil)
        for key in [20,21,23] {
            check(plan(fr,Rule.chrome,.other).resolve(Chord(key,3)) == nil)
        }
        var optIn = defaults
        optIn.global.enabled["editing.12.1"] = true
        check(Plan(optIn,app:editor,focus:.text,layout:fr).resolve(Chord(0,1)) == .send(Chord(0,8)))
        check(Plan(optIn,app:editor,focus:.text,layout:layout("French",.physical)).resolve(Chord(12,1)) == nil)
        check(plan(fr,Rule.chrome,.other).resolve(Chord(44,3)) == .send(Chord(44,10)))
        check(plan(de,Rule.chrome,.other).resolve(Chord(30,1)) == .send(Chord(30,8)))
        check(plan(de,Rule.safari,.other).resolve(Chord(44,1)) == .send(Chord(44,8)))
        for current in [de,fr] {
            check(plan(current,Rule.safari,.other).resolve(Chord(123,4)) == nil)
            check(plan(current,Rule.finder,.selection).resolve(Chord(117)) == .send(Chord(51,8)))
            check(plan(current,editor,.protected).resolve(Chord(8,1)) == nil)
            check(plan(current,"com.apple.Terminal").resolve(Chord(8,1)) == nil)
            check(plan(current).resolve(Chord(8,8)) == nil)
            check(plan(current).resolve(defaults.emergency) == .pause)
        }
        let unknown = KeyLayout(name:"Unknown",mode:.automatic,known:false)
        check(plan(unknown).resolve(Chord(8,1)) == nil)
        check(plan(unknown).resolve(Chord(115)) == .send(Chord(123,8)))
        check(plan(unknown).resolve(defaults.emergency) == .pause)
        var custom = defaults
        let copy = "editing.8.1"
        custom.global.targets[copy] = Chord(0,8)
        check(Plan(custom,app:editor,focus:.text,layout:fr).resolve(Chord(8,1)) == nil)
        check(Plan(custom,app:editor,focus:.text,layout:layout("French",.physical)).resolve(Chord(8,1)) == nil)
        check(Plan(custom,app:editor,focus:.text,layout:de).resolve(Chord(8,1)) == .send(Chord(0,8)))
        custom.apps[editor] = Profile(mode:.custom,rules:Overrides(targets:[copy:Chord(9,8)]))
        check(Plan(custom,app:editor,focus:.text,layout:fr).resolve(Chord(8,1)) == .send(Chord(9,8)))
        custom.apps[editor]?.select(.inherit)
        check(Plan(custom,app:editor,focus:.text,layout:fr).resolve(Chord(8,1)) == nil)
        check(Settings.decode(try JSONEncoder().encode(custom))?.global.targets[copy] == Chord(0,8))
        var missing = de
        missing.base[16] = nil
        check(plan(missing).resolve(Chord(16,1)) == nil)
        var duplicate = de
        duplicate.base[10] = "Z"
        check(plan(duplicate).resolve(Chord(16,1)) == nil)
        var engine = Engine()
        let event = CGEvent(keyboardEventSource:nil,virtualKey:16,keyDown:true)!
        event.flags = .maskControl
        event.setIntegerValueField(.eventSourceUnixProcessID,value:0)
        check(engine.handle(event,down:true,activation:1,resolve:plan(de).resolve) == .send(Chord(16,8)))
        event.setIntegerValueField(.keyboardEventAutorepeat,value:1)
        check(engine.handle(event,down:true,activation:2,resolve:plan(fr).resolve) == .suppress)
        check(engine.handle(event,down:false,activation:2,resolve:plan(fr).resolve) == .send(Chord(16,8)))
        check(de.spoken(Chord(16,8)) == "Command + Z")
        check(fr.spoken(Chord(123,5),windows:true) == "Control + Alt + Left arrow")
        check(de.spoken(defaults.emergency) == "Control + Shift + Option + P")
        print("\(count) layout checks passed")
    }
}
