import Carbon
import Foundation

enum LayoutMode: String, CaseIterable {
    case automatic = "Automatic"
    case physical = "US physical positions"

    static let preference = "keyboardLayoutMode"
    static func initial(_ stored:String?, upgrading:Bool) -> Self {
        stored.flatMap(Self.init(rawValue:)) ?? (upgrading ? .physical : .automatic)
    }
}

// One snapshot per input source change. This never reads a user's key events.
struct KeyLayout: Equatable {
    init(name:String,mode:LayoutMode,known:Bool) {
        self.name = name
        self.mode = mode
        self.known = known
    }
    static let us = KeyLayout(name:"US",mode:.physical,known:true)
    static let sources = ["com.apple.keylayout.US":"US", "com.apple.keylayout.ABC":"ABC",
                          "com.apple.keylayout.British":"British", "com.apple.keylayout.German":"German",
                          "com.apple.keylayout.French":"French"]
    let name:String
    let mode:LayoutMode
    let known:Bool
    var hardware = ""
    var base:[Int:String] = [:] { didSet { plainKeys = Self.index(base) } }
    var shifted:[Int:String] = [:] { didSet { shiftedKeys = Self.index(shifted) } }
    private var plainKeys:[String:Int] = [:]
    private var shiftedKeys:[String:Int] = [:]
    private static func index(_ chars:[Int:String]) -> [String:Int] {
        Dictionary(chars.map { ($0.value,$0.key) },uniquingKeysWith:{ _,_ in -1 })
    }
    var command:[Int:String] = [:]
    var limited:Bool { !known && mode == .automatic }
    var summary:String {
        if limited { return "Unrecognized source · letter and symbol shortcuts off" }
        if !known { return "Unrecognized source · using US key positions" }
        return name + (hardware.isEmpty ? "" : " · "+hardware) + (["US","ABC"].contains(name) ? "" : " · Preview")
    }

    static func property<T>(_ source:TISInputSource,_ key:CFString) -> T? {
        guard let raw = TISGetInputSourceProperty(source,key) else { return nil }
        return Unmanaged<AnyObject>.fromOpaque(raw).takeUnretainedValue() as? T
    }

    static func current(_ mode:LayoutMode) -> Self {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
            return Self(name:"Unknown",mode:mode,known:false)
        }
        return read(source,mode:mode)
    }

    static func read(_ source:TISInputSource,mode:LayoutMode,keyboard:UInt32 = UInt32(LMGetKbdType())) -> Self {
        let unknown = Self(name:"Unknown",mode:mode,known:false)
        guard let id:String = property(source,kTISPropertyInputSourceID),
              let name = sources[id], let data:Data = property(source,kTISPropertyUnicodeKeyLayoutData),
              data.count >= MemoryLayout<UCKeyboardLayout>.size else { return unknown }
        var result = Self(name:name,mode:mode,known:true)
        let type = KBGetLayoutType(Int16(truncatingIfNeeded:keyboard))
        if type == UInt32(kKeyboardISO) { result.hardware = "ISO" }
        else if type == UInt32(kKeyboardANSI) { result.hardware = "ANSI" }
        else { return unknown }
        data.withUnsafeBytes { bytes in
            let ptr = bytes.baseAddress!.assumingMemoryBound(to:UCKeyboardLayout.self)
            func character(_ key:Int,_ modifiers:UInt32) -> String? {
                var dead:UInt32 = 0, length = 0, chars = [UniChar](repeating:0,count:8)
                let code = UCKeyTranslate(ptr,UInt16(key),UInt16(kUCKeyActionDown),modifiers,
                                          keyboard,0,&dead,8,&length,&chars)
                guard code == noErr, dead == 0, length == 1, chars[0] > 32 else { return nil }
                let symbol = String(utf16CodeUnits:chars,count:1)
                return symbol.uppercased().count == 1 ? symbol.uppercased() : symbol
            }
            var plain = [Int:String](), upper = [Int:String]()
            for key in 0...50 {
                // The translation table can contain the ISO key on ANSI Macs too.
                guard key != kVK_ISO_Section || result.hardware == "ISO" else { continue }
                plain[key] = character(key,0)
                upper[key] = character(key,UInt32(shiftKey >> 8))
                result.command[key] = character(key,UInt32(cmdKey >> 8))
            }
            result.base = plain
            result.shifted = upper
        }
        return result.base.isEmpty ? unknown : result
    }

    // Non-printing keys keep their virtual codes. Shift for a symbol belongs
    // to the layout, while Shift for actions such as redo belongs to the rule.
    private func printable(_ key:Int) -> Bool { key <= 50 && key != 36 && key != 48 }
    func resolve(_ chord:Chord) -> Chord? {
        guard printable(chord.key) else { return chord }
        if limited { return nil }
        if mode == .physical { return chord }
        guard let us = Chord.names[chord.key] else { return nil }
        let plus = chord.key == 24 && chord.mods & 2 != 0
        let wanted = plus ? "+" : chord.key == 27 ? "-" : us
        let flags = plus ? chord.mods & ~2 : chord.mods
        if let key = plainKeys[wanted] { return key >= 0 ? Chord(key,flags) : nil }
        guard wanted.first?.isLetter == false, let key = shiftedKeys[wanted], key >= 0 else { return nil }
        return Chord(key,flags | 2)
    }

    func safe(_ chord:Chord,for rule:Rule) -> Bool {
        guard printable(chord.key) else { return true }
        guard !limited else { return false }
        if known && !base.isEmpty && base[chord.key] == nil { return false }
        if chord.mods & 8 != 0 {
            // Shifted number rows must never turn tab selection into screen capture.
            if rule.group == .browser && rule.input.mods == 1 && chord.mods == 10 &&
                [20,21,23].contains(chord.key) && shifted[chord.key]?.first?.isNumber == true { return false }
            let key = command[chord.key] ?? Chord.names[chord.key]
            let requiresQ = (rule.input == Chord(12,1) && chord.mods == 8) ||
                            (rule.group == .system && rule.input == Chord(37,8) && chord.mods == 9)
            if (key == "Q") != requiresQ { return false }
        }
        return true
    }

    func output(_ rule:Rule,app:String?,global:Overrides,local:Overrides) -> Action? {
        let action = rule.destination(app:app,global:global,local:local)
        guard case .send(let original) = action else { return action }
        let custom = (local.targets[rule.id] ?? global.targets[rule.id]).map(rule.accepts) == true
        guard let physical = custom ? original : resolve(original), safe(physical,for:rule) else { return nil }
        return .send(physical)
    }

    func acceptsPauseRecording(_ chord:Chord) -> Bool {
        guard Settings.acceptsPause(chord) else { return false }
        let label = keyName(chord.key)
        return label.utf8.count == 1 && ("A"..."Z").contains(label)
    }
    func keyName(_ key:Int) -> String {
        if known && !base.isEmpty && printable(key) { return base[key] ?? "Dead key" }
        return Chord.names[key] ?? "?"
    }
    func spoken(_ chord:Chord,windows:Bool = false) -> String {
        let names = [(1,"Control"),(2,"Shift"),(4,windows ? "Alt" : "Option"),(8,windows ? "Windows" : "Command")]
        let key = keyName(chord.key)
        let words = ["←":"Left arrow","→":"Right arrow","↑":"Up arrow","↓":"Down arrow",
                     "−":"Minus","-":"Minus","+":"Plus","=":"Equals","[":"Left bracket","]":"Right bracket"]
        let modifiers = names.filter { chord.mods & $0.0 != 0 }.map { $0.1 }
        return (modifiers + [words[key] ?? key]).joined(separator:" + ")
    }
    func label(_ chord:Chord,windows:Bool = false) -> String {
        var parts = chord.parts(windows:windows)
        parts[parts.count-1] = keyName(chord.key)
        return parts.joined(separator:windows ? "+" : "")
    }
}
