import ApplicationServices
let trusted = AXIsProcessTrusted()
print("Accessibility trusted:", trusted)
let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: 1 << CGEventType.keyDown.rawValue, callback: { _,_,event,_ in Unmanaged.passUnretained(event) }, userInfo: nil)
print("Session tap available:", tap != nil)
if let tap { CFMachPortInvalidate(tap) }
