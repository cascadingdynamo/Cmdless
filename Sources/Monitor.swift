import AppKit
import Carbon

final class Monitor {
    private var engine = Engine()
    private var cut = FinderCut() {
        didSet {
            if oldValue.pending != cut.pending {
                DispatchQueue.main.async { [weak self] in self?.cutChanged() }
            }
        }
    }
    var cutChanged: () -> Void = {}
    var cutPending: Bool { cut.pending }
    private var cutGeneration = 0
    private var clipboardCount: () -> Int = { NSPasteboard.general.changeCount }
    private var clipboardHasFiles: () -> Bool = {
        NSPasteboard.general.availableType(from:[.fileURL]) != nil
    }
    func cancelCut() {
        guard cut.tracking else { return }
        cutGeneration &+= 1
        cut.cancel()
    }
    private func checkCut() {
        guard cut.tracking else { return }
        guard context.current, context.id == Rule.finder, context.focus != .protected,
              !IsSecureEventInputEnabled() else { cancelCut(); return }
        let count = clipboardCount()
        cut.observe(count:count,files:clipboardHasFiles(),now:ProcessInfo.processInfo.systemUptime)
    }
    private func startCut() {
        cutGeneration &+= 1
        let generation = cutGeneration
        cut.begin(count:clipboardCount(),now:ProcessInfo.processInfo.systemUptime)
        // Finder receives the translated copy only after this callback returns.
        for delay in [45,120,280,520,650] {
            DispatchQueue.main.asyncAfter(deadline:.now() + .milliseconds(delay)) { [weak self] in
                guard let self, self.cutGeneration == generation, !self.cut.pending else { return }
                self.checkCut()
            }
        }
    }
    private var spotlight = SpotlightTap()
    private var pendingLaunch: DispatchWorkItem?
    private var launchStatus: String?
    var spotlightStatus: String { launchStatus ?? spotlight.result }
    private func cancelLaunch() {
        if let pendingLaunch {
            pendingLaunch.cancel()
            self.pendingLaunch = nil
            launchStatus = "Tap interrupted"
        }
    }
    private var tracksModifiers = false
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var recovery = Recovery()
    private var drainDeadline: TimeInterval?
    var recordingPause = false
    var voiceOver = false { didSet { spotlight.cancel() } }
    private var sleeping = false
    private var nextCheck: TimeInterval = 0
    private let context = Context()
    private var settings = Settings()
    private var plan = Plan(Settings(),app:"",focus:.unknown)
    private var fallback = Plan(Settings(),app:"",focus:.unknown)
    private var pausedImmediately = false
    private var timer: Timer?
    private(set) var trusted = false
    var status: (String,Bool,Bool) -> Void = { _,_,_ in }
    var pause: () -> Void = {}
    private var layout = KeyLayout.us
    var refreshLayout: () -> Void = {}
    func applyLayout(_ next:KeyLayout) {
        guard next != layout else { return }
        cancelCut()
        layout = next
        context.layoutChanged()
        compile(settingsChanged:true)
    }
    var deadlineReached: () -> Void = {}

    func start(_ value: Settings) {
        context.cadenceChanged = { [weak self] in self?.schedulePoll() }
        context.changed = { [weak self] in self?.compile() }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self,selector:#selector(active),name:NSWorkspace.didActivateApplicationNotification,object:nil)
        center.addObserver(self,selector:#selector(sleep),name:NSWorkspace.willSleepNotification,object:nil)
        center.addObserver(self,selector:#selector(wake),name:NSWorkspace.didWakeNotification,object:nil)
        update(value)
    }
    private func schedulePoll() {
        let quick = tap != nil && fallback.emergency != nil && context.needsFastPolling
        let interval: TimeInterval = quick ? 0.25 : 1
        guard timer?.timeInterval != interval else { return }
        timer?.invalidate()
        // Do not move the health deadline when the observer changes cadence.
        let remaining = nextCheck - ProcessInfo.processInfo.systemUptime
        let delay = nextCheck == 0 ? interval : max(0,min(interval,remaining))
        let tick = Timer(fire:Date().addingTimeInterval(delay),interval:interval,repeats:true) { [weak self] _ in self?.poll() }
        tick.tolerance = 0.04
        RunLoop.main.add(tick,forMode:.common)
        timer = tick
    }
    func update(_ value: Settings) {
        cancelCut()
        cancelLaunch()
        spotlight.cancel()
        settings = value
        pausedImmediately = value.paused
        compile(settingsChanged:true)
        if fallback.emergency == nil { context.unsubscribe() }
        check()
    }
    private var fallbackActivation = -1
    private func compile(settingsChanged:Bool = false) {
        if settingsChanged || fallbackActivation != context.activation {
            fallback = Plan(settings,app:context.id,focus:.unknown,game:context.game,layout:layout)
            fallbackActivation = context.activation
        }
        plan = context.focus == .unknown ? fallback :
            Plan(settings,app:context.id,focus:context.focus,game:context.game,layout:layout)
    }
    @objc private func active() {
        cancelCut()
        context.activate(NSWorkspace.shared.frontmostApplication)
        schedulePoll()
        if tap != nil && fallback.emergency != nil { context.refresh() }
    }
    @objc private func sleep() { sleeping = true; stop() }
    @objc private func wake() {
        refreshLayout()
        sleeping = false
        if !checkDeadline() { check() }
    }
    // Use the existing watchdog. Manual and Quick Pauses have no deadline.
    private func checkDeadline() -> Bool {
        guard settings.paused, let end = settings.pauseUntil, end <= Date() else { return false }
        deadlineReached()
        return true
    }
    func retry() { recovery = Recovery(); stop(); check() }
    private func poll() {
        if checkDeadline() { return }
        let now = ProcessInfo.processInfo.systemUptime
        if now + 0.05 >= nextCheck || timer?.timeInterval == 1 {
            check()
        }
        else if tap != nil && fallback.emergency != nil { context.refresh(periodic:true) }
    }

    func refreshStatus() { check() }
    private func check() {
        checkCut()
        nextCheck = ProcessInfo.processInfo.systemUptime + 1
        defer { schedulePoll() }
        trusted = AXIsProcessTrusted()
        if !trusted || !settings.enabled || settings.paused || sleeping || recovery.blocked {
            let now = ProcessInfo.processInfo.systemUptime
            if drainDeadline == nil { drainDeadline = now + 2 }
            if !trusted || sleeping || recovery.blocked || !engine.hasHeld || now >= (drainDeadline ?? now) {
                if tap != nil { stop() }
            }
            let reason = !settings.enabled ? "Disabled" : settings.paused ? "Paused" :
                !trusted ? "Accessibility required" : sleeping ? "Sleeping" : "Repeated interruptions · Retry required"
            status(reason,false,trusted)
            return
        }
        drainDeadline = nil
        if let tap, !CFMachPortIsValid(tap) || !CGEvent.tapIsEnabled(tap:tap) {
            recovery.record()
            stop()
            if recovery.blocked { status("Repeated interruptions · Retry required",false,trusted); return }
        }
        // Reconfigure only once any previous translated presses have drained.
        if tap != nil && tracksModifiers != (settings.spotlightKey != nil) && !engine.hasHeld { stop() }
        if tap == nil { install() }
        // Activation notifications handle switches immediately. The watchdog
        // reconciles missed notifications without scheduling duplicate reads.
        let previous = context.activation
        context.activate(NSWorkspace.shared.frontmostApplication)
        let secure = IsSecureEventInputEnabled()
        if tap != nil && fallback.emergency != nil && !secure {
            context.refresh(periodic:context.activation == previous)
        }
        let state = tap == nil ? "Event tap unavailable · Retry" : secure || context.focus == .protected ? "Secure Input" :
            plan.emergency == nil ? "Passing through" : "Active"
        status(state,tap != nil && !secure && plan.emergency != nil,trusted)
    }
    private func install() {
        var types: [CGEventType] = [.keyDown,.keyUp]
        tracksModifiers = settings.spotlightKey != nil
        if tracksModifiers {
            types += [.flagsChanged,.leftMouseDown,.rightMouseDown,.otherMouseDown,
                      .leftMouseUp,.rightMouseUp,.otherMouseUp,.scrollWheel]
        }
        let mask = types.reduce(UInt64(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(tap:.cgSessionEventTap,place:.headInsertEventTap,options:.defaultTap,
            eventsOfInterest:mask,callback:{ _,type,event,info in
                guard let info else { return Unmanaged.passUnretained(event) }
                let monitor = Unmanaged<Monitor>.fromOpaque(info).takeUnretainedValue()
                return monitor.receive(type,event) ? Unmanaged.passUnretained(event) : nil
            },userInfo:Unmanaged.passUnretained(self).toOpaque()) else { recovery.record(); return }
        tap = port
        source = CFMachPortCreateRunLoopSource(nil,port,0)
        CFRunLoopAddSource(CFRunLoopGetMain(),source,.commonModes)
        CGEvent.tapEnable(tap:port,enable:true)
    }
    func stop() {
        cancelCut()
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(),source,.commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        source = nil
        tap = nil
        cancelLaunch()
        spotlight = SpotlightTap()
        engine.reset()
        context.unsubscribe()
        context.invalidate()
    }

    // Send only a marked Space pair. Never hold a synthetic modifier or
    // consume either physical Command transition.
    var showSpotlight: () -> Void = {
        let source = CGEventSource(stateID:.hidSystemState)
        guard let down = CGEvent(keyboardEventSource:source,virtualKey:49,keyDown:true),
              let up = CGEvent(keyboardEventSource:source,virtualKey:49,keyDown:false) else { return }
        for event in [down,up] {
            Engine.translate(event,to:Chord(49,8))
            event.post(tap:.cghidEventTap)
        }
    }

    private var spotlightAllowed: Bool {
        settings.spotlightKey != nil && !recordingPause && !pausedImmediately && !sleeping &&
        plan.emergency != nil && !engine.hasHeld && !IsSecureEventInputEnabled() &&
        context.focus != .protected && context.current
    }

    private func modifierChanged(_ event:CGEvent) {
        guard let side = settings.spotlightKey else { return }
        let activation = context.activation
        if event.flags.contains(.maskCommand) { launchStatus = nil }
        guard spotlight.changed(event,side:side,activation:activation,
                                eligible:spotlightAllowed && !(voiceOver && event.flags.contains(.maskAlphaShift)),
                                hardwareDown:CGEventSource.keyState(.hidSystemState,
                                    key:CGKeyCode(truncatingIfNeeded:event.getIntegerValueField(.keyboardEventKeycode)))) else { return }
        // Allow the physical release to reach the session before checking
        // modifiers. Intervening input cancels this one-shot work item.
        let launch = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pendingLaunch = nil
            guard self.context.activation == activation, self.settings.spotlightKey == side,
                  self.spotlightAllowed,
                  CGEventSource.flagsState(.combinedSessionState)
                    .intersection([.maskCommand,.maskShift,.maskControl,.maskAlternate,.maskSecondaryFn]).isEmpty
                  else { self.launchStatus = "Context or modifiers changed"; return }
            self.launchStatus = "Sent Command-Space"
            self.showSpotlight()
        }
        pendingLaunch = launch
        DispatchQueue.main.asyncAfter(deadline:.now() + .milliseconds(12),execute:launch)
    }

    private func receive(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if pendingLaunch != nil { cancelLaunch() }
        if type == .flagsChanged {
            modifierChanged(event)
            return true
        }
        if tracksModifiers { spotlight.cancel() }
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            cancelCut()
            spotlight = SpotlightTap()
            if type == .tapDisabledByUserInput {
                pausedImmediately = true
                engine.reset()
                DispatchQueue.main.async { self.pause() }
                return true
            }
            recovery.record()
            engine.reset()
            if let tap, !recovery.blocked { CGEvent.tapEnable(tap:tap,enable:true) }
            else { DispatchQueue.main.async { self.check() } }
            return true
        }
        guard type == .keyDown || type == .keyUp else { return true }
        // A release with no translated key held cannot affect our state.
        if type == .keyUp && !engine.hasHeld { return true }
        guard !(recordingPause && context.id == Bundle.main.bundleIdentifier), !IsSecureEventInputEnabled(), context.focus != .protected else { cancelCut(); engine.reset(); return true }
        let down = type == .keyDown
        // Only validate foreground ownership for a mapped press, a held
        // repeat or Finder selection expiry. Plain typing avoids Launch Services.
        let rules = down && context.fresh ? plan : fallback
        // Keep VoiceOver modifier chords available, including the default
        // Control-Option-Shift-P combination. Never drop a paired key-up.
        let readerChord = voiceOver && (event.flags.contains([.maskControl,.maskAlternate]) ||
                                        event.flags.contains(.maskAlphaShift))
        let eligible = down && !readerChord && !pausedImmediately && rules.emergency != nil
        let finder = eligible && context.id == Rule.finder
        let finderActive = finder && context.current
        if cut.tracking && down {
            let input = Chord(event)
            let otherPaste = input.key == 9 && input != rules.filePaste
            if !finderActive || input.key == 53 || otherPaste ||
                (input.key == 8 && input.mods & 9 != 0) || input.key == 114 ||
                (context.fresh && context.focus == .text) { cancelCut() }
        }
        let result = engine.handle(event,down:down,activation:context.activation,
            repeatAction:{ original,current,action in
                guard eligible, finder ? finderActive : self.context.current else { return .suppress }
                return rules.repeated(original,current,action)
            }, resolve:{ chord in
                guard eligible, let action = rules.resolve(chord),
                      finder ? finderActive : self.context.current else { return nil }
                if finderActive {
                    if chord == rules.fileCut {
                        self.startCut()
                    } else if self.cut.tracking, chord == rules.filePaste, let move = rules.moveHere {
                        // Only the first eligible physical paste can consume this copy.
                        if self.cut.consume(count:self.clipboardCount(),now:ProcessInfo.processInfo.systemUptime) {
                            return .send(move)
                        }
                    }
                }
                return action
            })
        if finderActive && event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
            context.expireFinderSelection()
        }
        switch result {
        case .send(let target):
            Engine.translate(event,to:target)
            return true
        case .pause:
            if down && event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
                pausedImmediately = true
                DispatchQueue.main.async { self.pause() }
            }
            return false
        case .activityMonitor, .systemSettings:
            if down && event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
                let path = result == .activityMonitor ? "/System/Applications/Utilities/Activity Monitor.app" :
                    "/System/Applications/System Settings.app"
                DispatchQueue.main.async { NSWorkspace.shared.open(URL(fileURLWithPath:path)) }
            }
            return false
        case .finder:
            if down && event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
                DispatchQueue.main.async { NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser) }
            }
            return false
        case .suppress: return false
        case nil: return true
        }
    }
}

#if BENCHMARK
extension Monitor {
    func prepareBenchmark(_ front:NSRunningApplication) {
        context.activate(front)
        fallback = Plan(Settings(),app:"com.apple.TextEdit",focus:.unknown)
        plan = fallback
    }
    func prepareFileTest(_ focus:Focus, count:@escaping () -> Int, files:@escaping () -> Bool) {
        context.setBenchmarkID(Rule.finder)
        clipboardCount = count
        clipboardHasFiles = files
        fallback = Plan(Settings(),app:Rule.finder,focus:focus)
        plan = fallback
    }
    func observeTestCopy() { checkCut() }
    func finishFileTest(_ front:NSRunningApplication) {
        cancelCut()
        context.setBenchmarkID(front.bundleIdentifier ?? "")
        prepareBenchmark(front)
    }
    func configureTestTap(_ side:SpotlightKey?,action:@escaping () -> Void) {
        tracksModifiers = side != nil
        settings.spotlightKey = side
        spotlight = SpotlightTap()
        showSpotlight = action
    }
    func benchmarkEvent(_ type:CGEventType,_ event:CGEvent) -> Bool { receive(type,event) }
}
#endif
