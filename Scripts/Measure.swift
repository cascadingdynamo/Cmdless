// Run with swift Scripts/Measure.swift <Cmdless pid> <seconds>.
// Read only aggregate process counters. No keystrokes, window titles or app history.
import Foundation
import Darwin
import CoreGraphics

func fail(_ message:String) -> Never {
    FileHandle.standardError.write(Data((message+"\n").utf8))
    exit(1)
}
guard CommandLine.arguments.count == 3, let pid = Int32(CommandLine.arguments[1]), pid > 0,
      let duration = Int(CommandLine.arguments[2]), duration > 0 else {
    fail("Usage: swift Scripts/Measure.swift <Cmdless pid> <seconds>")
}
func tapEnabled() -> Bool? {
    var count:UInt32 = 0
    guard CGGetEventTapList(0,nil,&count) == .success else { return nil }
    var taps = [CGEventTapInformation](repeating:CGEventTapInformation(),count:Int(count)+16)
    guard CGGetEventTapList(UInt32(taps.count),&taps,&count) == .success else { return nil }
    return taps.prefix(Int(count)).contains { $0.tappingProcess == pid && $0.enabled }
}
func usage() -> rusage_info_v2 {
    var info = rusage_info_v2()
    let status = withUnsafeMutablePointer(to:&info) { ptr in
        ptr.withMemoryRebound(to:rusage_info_t?.self,capacity:1) {
            proc_pid_rusage(pid,RUSAGE_INFO_V2,$0)
        }
    }
    guard status == 0 else { fail("Unable to read process counters for PID \(pid)") }
    return info
}
let initial = usage()
let start = ProcessInfo.processInfo.systemUptime
var samples = [Double]()
var rss = [Double]()
var enabled = 0, unknown = 0
func mib(_ bytes:UInt64) -> Double { Double(bytes)/1048576 }
for index in 0...duration {
    Thread.sleep(forTimeInterval:max(0,start+Double(index)-ProcessInfo.processInfo.systemUptime))
    let info = usage()
    guard info.ri_proc_start_abstime == initial.ri_proc_start_abstime else { fail("Process changed") }
    samples.append(mib(info.ri_phys_footprint))
    rss.append(mib(info.ri_resident_size))
    switch tapEnabled() {
    case true: enabled += 1
    case nil: unknown += 1
    default: break
    }
    if index == duration {
        let elapsed = ProcessInfo.processInfo.systemUptime - start
        let cpu = Double(info.ri_user_time - initial.ri_user_time + info.ri_system_time - initial.ri_system_time)
        var timebase = mach_timebase_info_data_t()
        mach_timebase_info(&timebase)
        let seconds = cpu * Double(timebase.numer) / Double(timebase.denom) / 1e9
        print(String(format:"Elapsed %.2fs, CPU %.3fs (%.3f%% of one core)",elapsed,seconds,100*seconds/elapsed))
        print("Tap enabled at \(enabled)/\(samples.count) samples, unknown at \(unknown)")
        for (label,values) in [("Physical footprint",samples),("RSS",rss)] {
            print(label,String(format:"MiB start %.2f, median %.2f, peak %.2f, end %.2f",values[0],values.sorted()[values.count/2],values.max()!,values.last!))
        }
    }
}
