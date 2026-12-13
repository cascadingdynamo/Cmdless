import Foundation
import CoreGraphics

struct Chord: Codable, Hashable {
    var key: Int
    var mods: Int
    static let names = [
        0:"A",1:"S",2:"D",3:"F",4:"H",5:"G",6:"Z",7:"X",8:"C",9:"V",11:"B",
        12:"Q",13:"W",14:"E",15:"R",16:"Y",17:"T",18:"1",19:"2",20:"3",21:"4",
        22:"6",23:"5",24:"=",25:"9",26:"7",27:"−",28:"8",29:"0",30:"]",31:"O",
        32:"U",33:"[",34:"I",35:"P",36:"Return",37:"L",38:"J",40:"K",45:"N",46:"M",
        48:"Tab",51:"Backspace",53:"Esc",76:"Enter",96:"F5",114:"Insert",103:"F11",107:"F14",111:"F12",115:"Home",117:"Delete",119:"End",
        120:"F2",123:"←",124:"→",125:"↓",126:"↑"]
    var label: String {
        [(1,"⌃"),(2,"⇧"),(4,"⌥"),(8,"⌘")].filter { mods & $0.0 != 0 }.map(\.1).joined() + (Self.names[key] ?? "?")
    }
    init(_ key: Int, _ mods: Int = 0) { self.key = key; self.mods = mods }
    init(_ event: CGEvent) {
        key = Int(event.getIntegerValueField(.keyboardEventKeycode))
        let f = event.flags
        mods = (f.contains(.maskControl) ? 1 : 0) | (f.contains(.maskShift) ? 2 : 0)
            | (f.contains(.maskAlternate) ? 4 : 0) | (f.contains(.maskCommand) ? 8 : 0)
    }
    var flags: CGEventFlags {
        var f: CGEventFlags = []
        if mods & 1 != 0 { f.insert(.maskControl) }
        if mods & 2 != 0 { f.insert(.maskShift) }
        if mods & 4 != 0 { f.insert(.maskAlternate) }
        if mods & 8 != 0 { f.insert(.maskCommand) }
        return f
    }
}

enum Action: Equatable { case send(Chord), finder, activityMonitor, systemSettings, pause, suppress }

struct Engine {
    private var held: [Int: (action: Action, activation: Int, original: Chord)] = [:]
    var hasHeld: Bool { !held.isEmpty }
    static let marker: Int64 = 0x434D444C455353
    mutating func reset() { held.removeAll(keepingCapacity: true) }

    mutating func handle(_ event: CGEvent, down: Bool, activation: Int = 0,
                         repeatAction: (Chord,Chord,Action) -> Action? = { _,_,action in action },
                         resolve: (Chord) -> Action?) -> Action? {
        guard event.getIntegerValueField(.eventSourceUserData) != Self.marker,
              event.getIntegerValueField(.eventSourceUnixProcessID) <= 0 else { return nil }
        if !down {
            guard !held.isEmpty else { return nil }
            return held.removeValue(forKey:Int(event.getIntegerValueField(.keyboardEventKeycode)))?.action
        }
        let input = Chord(event)
        if event.getIntegerValueField(.keyboardEventAutorepeat) != 0 {
            guard let press = held[input.key] else { return nil }
            return press.activation == activation ? repeatAction(press.original,input,press.action) : .suppress
        }
        if !held.isEmpty { held[input.key] = nil }
        guard !event.flags.contains(.maskSecondaryFn) || input.key >= 96,
              let action = resolve(input) else { return nil }
        held[input.key] = (action,activation,input)
        return action
    }

    static func translate(_ event: CGEvent, to target: Chord) {
        event.setIntegerValueField(.eventSourceUserData, value: marker)
        event.setIntegerValueField(.keyboardEventKeycode, value: Int64(target.key))
        // Clear side-specific modifier bits too. Never synthesize flagsChanged events.
        var flags = event.flags.intersection([.maskAlphaShift, .maskNonCoalesced])
        if target.key >= 96 {
            flags.insert(.maskSecondaryFn)
            if target.key >= 123 { flags.insert(.maskNumericPad) }
        }
        event.flags = flags.union(target.flags)
    }
}

extension Chord {
    func parts(windows: Bool) -> [String] {
        let labels = windows ? ["Ctrl","Shift","Alt","Win"] : ["⌃","⇧","⌥","⌘"]
        let modifiers = labels.enumerated().compactMap { mods & (1 << $0.offset) != 0 ? $0.element : nil }
        return modifiers + [Self.names[key] ?? "?"]
    }
    var windows: String { parts(windows:true).joined(separator:"+") }
    static func normalized(_ term: String) -> String {
        term.lowercased().replacingOccurrences(of:"control",with:"ctrl")
            .replacingOccurrences(of:"command",with:"cmd").replacingOccurrences(of:"option",with:"alt")
            .replacingOccurrences(of:"windows",with:"win").replacingOccurrences(of:"⌘",with:"cmd")
            .replacingOccurrences(of:"⌃",with:"ctrl").replacingOccurrences(of:"⌥",with:"alt")
            .replacingOccurrences(of:"⇧",with:"shift").filter { !$0.isWhitespace && $0 != "+" }
    }
}

// Search the actual chord, independent of display order and keyboard notation.
struct ShortcutQuery {
    private(set) var modifiers = 0
    private(set) var key = ""
    let text: String
    let empty: Bool

    init(_ raw: String) {
        let term = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        empty = term.isEmpty
        text = Chord.normalized(term)
        var remaining = text
        let aliases = [("ctrl",1),("shift",2),("alt",4),("win",8),("cmd",8)]
        while let (prefix,flag) = aliases.first(where:{remaining.hasPrefix($0.0)}) {
            modifiers |= flag
            remaining.removeFirst(prefix.count)
        }
        if term == "+" || term.filter({ !$0.isWhitespace }).hasSuffix("++") { remaining = "plus" }
        switch remaining {
        case "left","leftarrow","arrowleft": key = "←"
        case "right","rightarrow","arrowright": key = "→"
        case "up","uparrow","arrowup": key = "↑"
        case "down","downarrow","arrowdown": key = "↓"
        case "minus","-","−": key = "−"
        case "plus": key = "+"
        case "equal","equals": key = "="
        case "del": key = "delete"
        case "ins": key = "insert"
        case "enter": key = "return"
        case "escape": key = "esc"
        default: key = remaining
        }
    }

    func matches(_ chord:Chord) -> Bool {
        if key.isEmpty { return modifiers != 0 && chord.mods & modifiers == modifiers }
        if key == "+" {
            return chord.key == 24 && (modifiers == 0 || chord.mods == modifiers || chord.mods == (modifiers | 2))
        }
        if modifiers != 0 && chord.mods != modifiers { return false }
        let name = Chord.names[chord.key]?.lowercased() ?? ""
        return name == key || (modifiers == 0 && key.count > 1 && name.hasPrefix(key))
    }
}

// A Windows logo key normally arrives as the corresponding Command key.
enum SpotlightKey: String, Codable, CaseIterable {
    case left = "Left", right = "Right", either = "Either"
    func includes(_ key:Int) -> Bool {
        (key == 55 && self != .right) || (key == 54 && self != .left)
    }
}

struct SpotlightTap {
    private var pending: (key:Int, timestamp:UInt64, activation:Int)?
    private var commandDown = false
    private(set) var result = "Waiting for a tap"
    mutating func cancel() { pending = nil }
    mutating func changed(_ event:CGEvent, side:SpotlightKey, activation:Int, eligible:Bool,
                          hardwareDown: @autoclosure () -> Bool = false) -> Bool {
        let key = Int(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags
        let pressed = flags.contains(.maskCommand)
        let first = !commandDown
        commandDown = pressed
        let start = pending
        pending = nil
        guard key == 54 || key == 55 else { return false }
        guard eligible else { result = "Unavailable in this context"; return false }
        guard side.includes(key) else { result = "Other Command key"; return false }
        guard flags.intersection([.maskControl,.maskShift,.maskAlternate,.maskSecondaryFn]).isEmpty,
              event.getIntegerValueField(.eventSourceUserData) != Engine.marker else {
            result = "Other modifiers"; return false
        }
        // Some system-delivered flags changes carry a process ID. Check the
        // hardware state before accepting such a press, then pair its release.
        if pressed {
            guard event.getIntegerValueField(.eventSourceUnixProcessID) <= 0 ||
                  hardwareDown() else {
                result = "No physical press"; return false
            }
            if first {
                pending = (key,event.timestamp,activation)
                result = "Pressed"
            }
            return false
        }
        guard let start, start.key == key, start.activation == activation,
              event.timestamp > start.timestamp else {
            if result == "Pressed" { result = "Tap interrupted" }
            return false
        }
        guard event.timestamp - start.timestamp <= 350_000_000 else {
            result = "Held too long"; return false
        }
        result = "Tap recognized"
        return true
    }
}


// Keep only a generation number, never a clipboard item, path or URL.
struct FinderCut {
    private var initial: Int?
    private var confirmed: Int?
    private var deadline: TimeInterval = 0
    var pending: Bool { confirmed != nil }
    var tracking: Bool { initial != nil || pending }
    mutating func cancel() { self = Self() }

    mutating func begin(count:Int, now:TimeInterval) {
        initial = count
        confirmed = nil
        deadline = now + 0.6
    }

    mutating func observe(count:Int, files:@autoclosure () -> Bool, now:TimeInterval) {
        guard tracking else { return }
        guard now < deadline else { cancel(); return }
        if let confirmed {
            if confirmed != count { cancel() }
        } else if let initial, count != initial {
            guard count == initial &+ 1, files() else { cancel(); return }
            self.initial = nil
            confirmed = count
            deadline = now + 120
        }
    }

    mutating func consume(count:Int, now:TimeInterval) -> Bool {
        defer { cancel() }
        return confirmed == count && now < deadline
    }
}
