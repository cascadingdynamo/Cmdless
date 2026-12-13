import SwiftUI
import Darwin

// Exercise the same view hierarchy offscreen using an in-memory model.
// No user preferences, permission prompts, keyboard taps or ordered windows.
@main enum SettingsCycles {
    static func footprint() -> Double {
        var info = rusage_info_v2()
        let result = withUnsafeMutablePointer(to:&info) {
            $0.withMemoryRebound(to:rusage_info_t?.self,capacity:1) {
                proc_pid_rusage(getpid(),RUSAGE_INFO_V2,$0)
            }
        }
        precondition(result == 0)
        return Double(info.ri_phys_footprint) / 1048576
    }

    @MainActor static func main() {
        _ = NSApplication.shared
        let model = Model(preview:Settings(onboarded:true))
        model.sourceApp = Rule.safari
        model.trusted = true
        model.live = true
        model.status = "Active"
        let settle = TimeInterval(CommandLine.arguments.dropFirst().first ?? "0.5") ?? 0.5
        var warm:Double = 0
        var windows = [() -> Bool]()
        var hosts = [() -> Bool]()
        for cycle in 1...20 {
            autoreleasepool {
                model.section = .general
                let host = NSHostingController(rootView:Preferences(model:model))
                let window = NSWindow(contentViewController:host)
                window.styleMask = [.titled,.closable,.miniaturizable]
                window.isReleasedWhenClosed = false
                windows.append { [weak window] in window != nil }
                hosts.append { [weak host] in host != nil }
                for pane in Pane.allCases {
                    model.section = pane
                    window.layoutIfNeeded()
                    RunLoop.main.run(until:Date().addingTimeInterval(0.10))
                    window.layoutIfNeeded()
                }
                window.close()
                DispatchQueue.main.async { [weak window] in window?.contentViewController = nil }
            }
            autoreleasepool {
                RunLoop.main.run(until:Date().addingTimeInterval(cycle == 5 || cycle == 20 ? settle : 0.08))
            }
            if cycle == 5 || cycle == 20 {
                let memory = footprint()
                let retained = windows.filter { $0() }.count
                let controllers = hosts.filter { $0() }.count
                print("Cycle",cycle,"footprint MiB",memory,"retained windows",retained,"retained hosts",controllers)
                if cycle == 5 { warm = memory }
                else {
                    print("Footprint change MiB",memory-warm)
                    precondition(retained == 0 && controllers == 0)
                }
            }
        }
    }
}
