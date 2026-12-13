import CoreGraphics
@main enum Prototype {
    static func main() {
        var engine = Engine()
        for key in [8,9] {
            for terminal in [false,true] {
                for mod in [1,8] {
                    for down in [true,false] {
                        let event = CGEvent(keyboardEventSource:nil,virtualKey:CGKeyCode(key),keyDown:down)!
                        event.flags = Chord(key,mod).flags
                        event.setIntegerValueField(.eventSourceUnixProcessID,value:0)
                        let result = engine.handle(event,down:down) { input in
                            !terminal && input.mods == 1 ? .send(Chord(key,8)) : nil
                        }
                        precondition((result != nil) == (!terminal && mod == 1))
                        if case .send(let target) = result {
                            Engine.translate(event,to:target)
                            precondition(Chord(event) == Chord(key,8))
                            precondition(engine.handle(event,down:down) { _ in .pause } == nil)
                        }
                    }
                }
            }
        }
        print("Synthetic copy/paste event checks passed")
    }
}
