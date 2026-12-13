import Foundation

// Exercise the real run-loop timer while paused. The harness never installs an event tap.
@main enum PauseWatchdog {
    static func main() {
        var settings = Settings()
        settings.beginPause(.fiveMinutes,now:Date().addingTimeInterval(-298.5))
        let monitor = Monitor()
        var callbacks = 0
        monitor.deadlineReached = {
            precondition(settings.expirePause())
            callbacks += 1
            settings.beginPause(.manual)
            monitor.update(settings)
        }
        monitor.start(settings)
        RunLoop.main.run(until:Date().addingTimeInterval(3.5))
        precondition(callbacks == 1 && settings.paused && settings.pauseUntil == nil)
        monitor.stop()
        print("Timed pause watchdog fired once and honored subsequent manual pause")
    }
}
