
import AppKit
import Carbon
import Foundation

private func globalHotKeyCallback(
    nextHandler: EventHandlerCallRef?,
    theEvent: EventRef?,
    userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let theEvent, let userData else { return OSStatus(eventNotHandledErr) }

    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        theEvent,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )

    if status == noErr, hotKeyID.signature == 0x47494E54 {
        let manager = Unmanaged<GlobalHotKeyManager>.fromOpaque(userData).takeUnretainedValue()
        MainActor.assumeIsolated { manager.invoke(identifier: hotKeyID.id) }
        return noErr
    }

    return OSStatus(eventNotHandledErr)
}

@MainActor
final class GlobalHotKeyManager {
    private var handlerRef: EventHandlerRef?
    private var hotKeyRefs: [UInt32: EventHotKeyRef?] = [:]
    private var closures: [UInt32: () -> Void] = [:]
    private var nextIdentifier: UInt32 = 1

    init() {
        installHandlerIfNeeded()
    }


    deinit {
        for case let ref? in hotKeyRefs.values { UnregisterEventHotKey(ref) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
    }

    @discardableResult
    func register(_ descriptor: ShortcutDescriptor, exclusive: Bool = false, handler: @escaping () -> Void) -> Bool {
        installHandlerIfNeeded()
        guard handlerRef != nil else { return false }
        let identifier = nextIdentifier
        nextIdentifier += 1

        let hotKeyID = EventHotKeyID(signature: OSType(0x47494E54), id: identifier)
        var hotKeyRef: EventHotKeyRef?

        let status = RegisterEventHotKey(
            UInt32(descriptor.keyCode),
            descriptor.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            exclusive ? UInt32(kEventHotKeyExclusive) : 0,
            &hotKeyRef
        )

        guard status == noErr, let hotKeyRef else { return false }
        hotKeyRefs[identifier] = hotKeyRef
        closures[identifier] = handler
        return true
    }

    func unregisterAll() {
        for ref in hotKeyRefs.values {
            if let ref {
                UnregisterEventHotKey(ref)
            }
        }
        hotKeyRefs.removeAll()
        closures.removeAll()
        if let handlerRef {
            RemoveEventHandler(handlerRef)
            self.handlerRef = nil
        }
    }

    fileprivate func invoke(identifier: UInt32) {
        closures[identifier]?()
    }

    private func installHandlerIfNeeded() {
        guard handlerRef == nil else { return }

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        InstallEventHandler(
            GetApplicationEventTarget(),
            globalHotKeyCallback,
            1,
            &eventSpec,
            Unmanaged.passUnretained(self).toOpaque(),
            &handlerRef
        )
    }
}
