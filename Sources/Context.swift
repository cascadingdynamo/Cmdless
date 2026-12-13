import AppKit
import Carbon
import ApplicationServices

// Only ask for roles and selection metadata. Never request text or field values.
private func inspect(_ pid: pid_t, finder: Bool) -> Focus {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.08)
    func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }
    guard let item = attribute(app,kAXFocusedUIElementAttribute),
          CFGetTypeID(item) == AXUIElementGetTypeID() else { return .unknown }
    let element = item as! AXUIElement
    guard let role = attribute(element,kAXRoleAttribute) as? String else { return .unknown }
    if attribute(element,kAXSubroleAttribute) as? String == kAXSecureTextFieldSubrole { return .protected }
    if [kAXTextAreaRole,kAXTextFieldRole,kAXComboBoxRole].contains(role) { return .text }
    if finder && [kAXListRole,kAXOutlineRole,kAXTableRole,kAXBrowserRole].contains(role) {
        guard let window = attribute(element,kAXWindowAttribute),
              CFGetTypeID(window) == AXUIElementGetTypeID(),
              attribute(window as! AXUIElement,kAXSubroleAttribute) as? String == kAXStandardWindowSubrole
        else { return .unknown }
        for name in [kAXSelectedRowsAttribute,kAXSelectedChildrenAttribute] {
            var count = 0
            if AXUIElementGetAttributeValueCount(element,name as CFString,&count) == .success && count > 0 {
                return .selection
            }
        }
        return .folder
    }
    return .other
}

final class Context {
    private let queue = DispatchQueue(label:"Cmdless.focus",qos:.userInitiated)
    private var observer: AXObserver?
    private var subscriptionEpoch = 0
    private var subscribing = false
    private var retry = ObserverRetry()
    private var needsRefresh = false
    private var cadence = FocusCadence()
    var needsFastPolling: Bool {
        cadence.fast(finder:id == Rule.finder,observed:observer != nil,
                     local:app?.processIdentifier == ProcessInfo.processInfo.processIdentifier)
    }
    var cadenceChanged: () -> Void = {}
    private var busy = false
    private var generation = 0
    private var app: NSRunningApplication?
    private(set) var id = ""
    private(set) var game = false
    private(set) var focus = Focus.unknown
    private(set) var activation = 0
    private var updated: TimeInterval = 0
    var changed: () -> Void = {}
    var current: Bool { app?.isActive == true }
    var fresh: Bool {
        let age = ProcessInfo.processInfo.systemUptime - updated
        if id == Rule.finder { return observer != nil && age < 0.32 }
        return age < (observer == nil ? 0.55 : 1.3)
    }

    // Preserve held releases while preventing repeats across layout changes.
    func layoutChanged() { activation &+= 1 }

    func activate(_ front: NSRunningApplication?) {
        // Comparing NSRunningApplication instances can fetch launch metadata.
        // The watchdog normally sees exactly the same process.
        if app === front { return }
        if let app, let front, app.processIdentifier == front.processIdentifier,
           !app.isTerminated { return }
        unsubscribe()
        activation &+= 1
        app = front
        id = front?.bundleIdentifier ?? ""
        game = isGameBundle(front?.bundleURL)
        generation &+= 1
        updated = 0
        focus = .unknown
        changed()
    }
    func expireFinderSelection() {
        generation &+= 1
        updated = 0
        let ticket = generation
        // Let Finder process the original key before requesting fresh metadata.
        DispatchQueue.main.asyncAfter(deadline:.now() + .milliseconds(35)) { [weak self] in
            guard let self, self.generation == ticket, self.current else { return }
            self.refresh()
        }
    }
    func unsubscribe() {
        generation &+= 1
        updated = 0
        needsRefresh = false
        subscriptionEpoch &+= 1
        subscribing = false
        retry = ObserverRetry()
        cadence = FocusCadence()
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(),AXObserverGetRunLoopSource(observer),.commonModes)
        }
        observer = nil
    }
    private func makeObserver(_ pid:pid_t) -> AXObserver? {
        var candidate: AXObserver?
        let error = AXObserverCreate(pid,{ sender,_,_,info in
            guard let info else { return }
            let context = Unmanaged<Context>.fromOpaque(info).takeUnretainedValue()
            guard context.observer === sender else { return }
            context.invalidate()
            context.refresh()
        },&candidate)
        guard error == .success, let candidate else { return nil }
        let target = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(target,0.08)
        let owner = Unmanaged.passUnretained(self).toOpaque()
        guard AXObserverAddNotification(candidate,target,kAXFocusedUIElementChangedNotification as CFString,
                                        owner) == .success else { return nil }
        AXObserverAddNotification(candidate,target,kAXFocusedWindowChangedNotification as CFString,owner)
        return candidate
    }
    private func subscribe(_ pid: pid_t) {
        guard observer == nil, !subscribing, retry.ready(at:ProcessInfo.processInfo.systemUptime) else { return }
        subscribing = true
        let epoch = subscriptionEpoch
        queue.async {
            let candidate = self.makeObserver(pid)
            DispatchQueue.main.async {
                guard self.subscriptionEpoch == epoch else { return }
                self.subscribing = false
                guard let candidate else {
                    self.retry.failed(at:ProcessInfo.processInfo.systemUptime)
                    return
                }
                self.retry = ObserverRetry()
                self.observer = candidate
                self.cadenceChanged()
                CFRunLoopAddSource(CFRunLoopGetMain(),AXObserverGetRunLoopSource(candidate),.commonModes)
            }
        }
    }
    func invalidate() {
        generation &+= 1
        updated = 0
        if focus != .unknown { focus = .unknown; changed() }
    }
    func refresh(periodic: Bool = false) {
        // Only a real context event needs to queue another request while busy.
        if busy { if !periodic { needsRefresh = true }; return }
        guard let pid = app?.processIdentifier, !id.isEmpty else { return }
        guard !IsSecureEventInputEnabled() else { return }
        if pid == ProcessInfo.processInfo.processIdentifier {
            let result: Focus = NSApp.keyWindow?.firstResponder is NSTextView ? .text : .other
            updated = ProcessInfo.processInfo.systemUptime
            if result != focus { focus = result; changed() }
            return
        }
        if periodic {
            let age = ProcessInfo.processInfo.systemUptime - updated
            // An observer or Finder key refresh just supplied this tick's data.
            if age < (id == Rule.finder ? 0.04 : observer == nil ? 0.20 : 0.24) { return }
        }
        subscribe(pid)
        busy = true
        let ticket = generation, finder = id == Rule.finder
        let requested = ProcessInfo.processInfo.systemUptime
        queue.async {
            let result = inspect(pid,finder:finder)
            DispatchQueue.main.async {
                self.busy = false
                if self.needsRefresh {
                    self.needsRefresh = false
                    self.refresh()
                }
                guard ticket == self.generation else { return }
                let fast = self.needsFastPolling
                self.cadence.record(result)
                if self.needsFastPolling != fast { self.cadenceChanged() }
                self.updated = requested
                if result != self.focus { self.focus = result; self.changed() }
            }
        }
    }
}

func isGameBundle(_ url:URL?) -> Bool {
    url.flatMap { Bundle(url:$0)?.object(forInfoDictionaryKey:"LSApplicationCategoryType") as? String }?.contains("games") == true
}

#if BENCHMARK
extension Context {
    // Keep the actual front process for the ownership guard. Fake the app ID
    // only during a synchronous event sequence with no posted input.
    func setBenchmarkID(_ value:String) {
        generation &+= 1
        updated = 0
        id = value
    }
}
#endif
