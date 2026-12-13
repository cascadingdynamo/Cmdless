import Foundation
import CoreGraphics

// Emit a reproducible transcript from generated inputs only. No event posting.
// Compare the transcript with one produced from the previous release.
@main enum Replay {
    static func main() throws {
        if CommandLine.arguments.count == 3 {
            let input = CommandLine.arguments[1], output = CommandLine.arguments[2]
            var s = Settings(onboarded:true)
            if input == "-" {
                s.global.targets["editing.8.1"] = Chord(0,8)
                s.apps[Rule.safari] = Profile(mode:.custom,rules:Overrides(enabled:["editing.6.1":false]))
            } else {
                s = Settings.decode(try Data(contentsOf:URL(fileURLWithPath:input)))!
            }
            precondition(s.version == 2 && s.global.targets["editing.8.1"] == Chord(0,8))
            precondition(s.apps[Rule.safari]?.rules.enabled["editing.6.1"] == false)
            if input != "-" { s.apps[Rule.safari]?.rules.targets["editing.9.1"] = Chord(9,10) }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            try encoder.encode(s).write(to:URL(fileURLWithPath:output))
            return
        }
        let editor = "com.apple.TextEdit"
        var baseline = Settings()
        if Rule.all.contains(where:{ $0.id == "finder.7.1" }) {
            baseline.global.enabled["finder.7.1"] = false
            baseline.global.enabled["browser.45.3"] = false
        }
        let plans = [(editor,Focus.text),(editor,.unknown),(Rule.finder,.folder),
                     (Rule.finder,.selection),(Rule.chrome,.other),(Rule.safari,.text),
                     (Rule.firefox,.other),("com.apple.Terminal",.other),(editor,.protected)]
            .map { Plan(baseline,app:$0.0,focus:$0.1) }
        var state:UInt64 = 0x054
        func next(_ n:Int) -> Int {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Int(state >> 32) % n
        }
        var engine = Engine()
        // Keep the 0.5.4 input pool stable. New shortcuts have dedicated tests.
        let additions = ["editing.9.3","editing.114.1","editing.114.2","editing.117.2",
                         "browser.45.3","browser.96.0","browser.48.1","browser.48.3",
                         "finder.7.1","finder.36.4","system.53.3","system.34.8"]
        let inputs = Rule.all.filter { !additions.contains($0.id) }.map(\.input) + [Settings().emergency,Chord(8,8),Chord(7)]
        var activation = 0
        let event = CGEvent(keyboardEventSource:nil,virtualKey:0,keyDown:true)!
        func step(_ input:Chord,_ down:Bool,_ repeating:Bool = false) {
            event.type = down ? .keyDown : .keyUp
            event.setIntegerValueField(.keyboardEventKeycode,value:Int64(input.key))
            event.setIntegerValueField(.keyboardEventAutorepeat,value:repeating ? 1 : 0)
            event.setIntegerValueField(.eventSourceUnixProcessID,value:0)
            event.setIntegerValueField(.eventSourceUserData,value:0)
            event.flags = input.flags
            let plan = plans[activation % plans.count]
            let action = engine.handle(event,down:down,activation:activation,
                                       repeatAction:plan.repeated,resolve:plan.resolve)
            switch action {
            case .send(let target):
                Engine.translate(event,to:target)
                print("send",Chord(event).key,Chord(event).mods,engine.hasHeld)
            case .finder: print("finder",engine.hasHeld)
            case .pause: print("pause",engine.hasHeld)
            case .suppress: print("suppress",engine.hasHeld)
            case nil: print("pass",engine.hasHeld)
            default: preconditionFailure("Unexpected action for baseline input")
            }
        }
        for _ in 0..<20_000 {
            let first = inputs[next(inputs.count)], second = inputs[next(inputs.count)]
            step(first,true)
            step(second,true)
            if next(3) == 0 { activation += 1 }
            step(Chord(first.key,next(16)),true,true)
            step(second,false)
            step(first,false)
            if next(4) == 0 { activation += 1 }
        }
    }
}
