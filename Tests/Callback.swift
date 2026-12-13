import AppKit
import Carbon

// Synthetic events only. Never install a tap, post an event or inspect field contents.
@main enum Callback {
    static func main() {
        guard let front = NSWorkspace.shared.frontmostApplication,
              front.bundleIdentifier != Rule.finder, !IsSecureEventInputEnabled() else {
            print("Run with a non-Finder app active and Secure Input off.")
            exit(2)
        }
        let monitor = Monitor()
        monitor.prepareBenchmark(front)
        let count = 10_000
        func report(_ name:String,_ times:[UInt64]) {
            let values = times.sorted()
            print("\(name) ns p50 \(values[count/2]) p95 \(values[count*95/100]) p99 \(values[count*99/100]) max \(values.last!)")
        }
        var overhead = [UInt64]()
        for _ in 0..<count {
            let start = DispatchTime.now().uptimeNanoseconds
            overhead.append(DispatchTime.now().uptimeNanoseconds - start)
        }
        report("Clock",overhead)
        for match in [false,true] {
            let press = CGEvent(keyboardEventSource:nil,virtualKey:8,keyDown:true)!
            let release = CGEvent(keyboardEventSource:nil,virtualKey:8,keyDown:false)!
            var down = [UInt64](), up = [UInt64]()
            for _ in 0..<count {
                for event in [press,release] {
                    event.setIntegerValueField(.eventSourceUnixProcessID,value:0)
                    event.setIntegerValueField(.eventSourceUserData,value:0)
                    event.flags = match ? .maskControl : []
                }
                let start = DispatchTime.now().uptimeNanoseconds
                let sent = monitor.benchmarkEvent(.keyDown,press)
                let middle = DispatchTime.now().uptimeNanoseconds
                let released = monitor.benchmarkEvent(.keyUp,release)
                let end = DispatchTime.now().uptimeNanoseconds
                guard sent && released, press.flags.contains(.maskCommand) == match,
                      release.flags.contains(.maskCommand) == match else {
                    print("Context changed, discard run.")
                    exit(2)
                }
                down.append(middle-start)
                up.append(end-middle)
            }
            report(match ? "Match" : "Miss",down)
            report(match ? "Paired release" : "Ordinary release",up)
        }
        // Test actual callback routing without ever posting an event.
        var checks = 0
        func verify(_ key:Int, _ mods:Int, _ type:CGEventType = .keyDown,
                    output:Chord? = nil, held:Bool = false, swallow:Bool = false,
                    source:Int64 = 0, line:Int = #line) {
            let event = CGEvent(keyboardEventSource:nil,virtualKey:CGKeyCode(key),keyDown:type == .keyDown)!
            event.flags = Chord(key,mods).flags
            event.setIntegerValueField(.eventSourceUnixProcessID,value:source)
            event.setIntegerValueField(.keyboardEventAutorepeat,value:held ? 1 : 0)
            let pass = monitor.benchmarkEvent(type,event)
            precondition(pass != swallow && Chord(event) == (output ?? Chord(key,mods)),
                         "Callback regression at line \(line)")
            precondition((event.getIntegerValueField(.eventSourceUserData) == Engine.marker) == (output != nil))
            checks += 1
        }
        let copy = Chord(8,8), paste = Chord(9,8)
        var launches = 0
        func flag(_ down:Bool) {
            let event = CGEvent(keyboardEventSource:nil,virtualKey:55,keyDown:down)!
            event.type = .flagsChanged
            event.flags = down ? .maskCommand : []
            event.timestamp = down ? 1_000_000 : 91_000_000
            event.setIntegerValueField(.eventSourceUnixProcessID,value:0)
            precondition(monitor.benchmarkEvent(.flagsChanged,event))
            precondition(event.flags.contains(.maskCommand) == down)
            checks += 1
        }
        monitor.configureTestTap(nil) { launches += 1 }
        flag(true)
        flag(false)
        RunLoop.main.run(until:Date().addingTimeInterval(0.05))
        precondition(launches == 0)
        monitor.configureTestTap(.left) { launches += 1 }
        flag(true)
        flag(false)
        RunLoop.main.run(until:Date().addingTimeInterval(0.05))
        precondition(launches == 1,"Test with a non-Finder app active and no modifiers held")
        flag(true)
        flag(false)
        precondition(monitor.benchmarkEvent(.leftMouseDown,CGEvent(source:nil)!))
        RunLoop.main.run(until:Date().addingTimeInterval(0.05))
        precondition(launches == 1)
        for type in [CGEventType.leftMouseDown,.rightMouseDown,.otherMouseDown,.scrollWheel] {
            flag(true)
            precondition(monitor.benchmarkEvent(type,CGEvent(source:nil)!))
            flag(false)
        }
        flag(true)
        verify(8,8)
        flag(false)
        flag(true)
        verify(49,8)
        flag(false)
        monitor.recordingPause = true
        flag(true)
        flag(false)
        monitor.recordingPause = false
        flag(true)
        monitor.prepareBenchmark(.current)
        flag(false)
        monitor.prepareBenchmark(front)
        RunLoop.main.run(until:Date().addingTimeInterval(0.05))
        precondition(launches == 1)
        monitor.configureTestTap(nil) { launches += 1 }
        monitor.voiceOver = true
        verify(35,7) // VoiceOver gets Control-Option-Shift-P
        verify(35,0,.keyUp)
        verify(8,1,output:copy)
        verify(8,7,.keyUp,output:copy)
        monitor.voiceOver = false
        verify(9,3,output:Chord(9,14))
        verify(9,3,held:true,swallow:true)
        verify(9,0,.keyUp,output:Chord(9,14))
        verify(9,10)
        verify(9,10,.keyUp)
        verify(8,1,.keyUp) // Unpaired release
        verify(8,1,source:99)
        verify(8,8) // Native Command shortcut
        verify(8,1,output:copy)
        verify(9,1,output:paste)
        verify(0,0,.keyUp) // Unrelated release while two keys are held
        verify(8,1,held:true,swallow:true)
        verify(8,0,.keyUp,output:copy)
        verify(8,0,.keyUp)
        verify(9,0,.keyUp,output:paste)
        // No fresh focus. Navigation must pass through unchanged.
        verify(123,1)
        verify(115,0)
        verify(8,1,output:copy)
        monitor.prepareBenchmark(.current)
        verify(8,1,held:true,swallow:true)
        verify(8,0,.keyUp,output:copy)
        verify(8,1) // Inactive front owner
        monitor.prepareBenchmark(front)
        var countToken = 5, fileTypes = true
        func finder(_ focus:Focus) {
            monitor.prepareFileTest(focus,count:{countToken},files:{fileTypes})
        }
        func startCut() {
            finder(.selection)
            verify(7,1,output:copy)
            verify(7,0,.keyUp,output:copy)
            countToken += 1
            monitor.observeTestCopy()
            precondition(monitor.cutPending == fileTypes)
            finder(.folder)
        }
        func ctrlV(_ expected:Chord) {
            verify(9,1,output:expected)
            verify(9,1,held:true,swallow:true)
            verify(9,0,.keyUp,output:expected)
            precondition(!monitor.cutPending)
        }
        startCut()
        ctrlV(Chord(9,12))
        ctrlV(paste)
        startCut()
        verify(53,0)
        ctrlV(paste)
        startCut()
        countToken += 1
        ctrlV(paste)
        startCut()
        finder(.unknown)
        ctrlV(paste)
        startCut()
        verify(8,1,output:copy)
        verify(8,0,.keyUp,output:copy)
        ctrlV(paste)
        fileTypes = false
        startCut()
        ctrlV(paste)
        monitor.finishFileTest(front)
        verify(8,1,output:copy)
        monitor.update(Settings(enabled:false))
        verify(8,1,held:true,swallow:true)
        verify(8,0,.keyUp,output:copy)
        verify(8,1)
        verify(8,1,.keyUp)
        print("\(checks) synthetic callback regressions passed")
    }
}
