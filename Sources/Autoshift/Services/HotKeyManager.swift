import Carbon
import Foundation

/// Global hotkey registration powered by Carbon RegisterEventHotKey.
/// Does NOT require Accessibility permissions.
@MainActor
final class HotKeyManager {
    var onHotKeyTriggered: ((UUID) -> Void)?

    private struct Key: Hashable {
        let code: UInt32
        let modifiers: UInt32

        init(_ rule: ShortcutRule) {
            code = rule.keyCode
            modifiers = rule.carbonModifiers
        }
    }

    private typealias Registration = (id: UInt32, ref: EventHotKeyRef)

    private var eventHandlerRef: EventHandlerRef?
    private var registrations: [Key: Registration] = [:]
    private var idToRuleUUID: [UInt32: UUID] = [:]
    private var activeRulesSnapshot: [ShortcutRule] = []
    private var nextNumericID: UInt32 = 1

    private let signature: OSType = 0x41534846 // 'ASHF'

    init() {
        installHandler()
    }

    deinit {
        for registration in registrations.values {
            UnregisterEventHotKey(registration.ref)
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }

    func updateHotKeys(_ rules: [ShortcutRule]) {
        let enabledRules = rules.filter(\.enabled)
        let hasOrphanRegistrations = registrations.count != idToRuleUUID.count
        guard enabledRules != activeRulesSnapshot || hasOrphanRegistrations else { return }
        activeRulesSnapshot = enabledRules

        let desired = Dictionary(enabledRules.map { (Key($0), $0) }, uniquingKeysWith: { first, _ in first })
        for (key, registration) in registrations where desired[key] == nil {
            UnregisterEventHotKey(registration.ref)
            registrations.removeValue(forKey: key)
            idToRuleUUID.removeValue(forKey: registration.id)
        }
        for (key, rule) in desired {
            guard let registration = registrations[key] ?? register(rule) else { continue }
            registrations[key] = registration
            idToRuleUUID[registration.id] = rule.id
        }
    }

    func prepareHotKey(_ rule: ShortcutRule, isPaused: Bool) -> Bool {
        let key = Key(rule)
        if registrations[key] != nil { return true }
        guard let registration = register(rule) else { return false }

        if isPaused {
            UnregisterEventHotKey(registration.ref)
        } else {
            // Keep the successful registration for updateHotKeys to adopt when the rule is saved.
            registrations[key] = registration
        }
        return true
    }

    func isRegistered(_ rule: ShortcutRule) -> Bool {
        guard let registration = registrations[Key(rule)] else { return false }
        return idToRuleUUID[registration.id] == rule.id
    }

    private func register(_ rule: ShortcutRule) -> Registration? {
        guard eventHandlerRef != nil else { return nil }
        let numericID = nextNumericID
        nextNumericID &+= 1
        if nextNumericID == 0 { nextNumericID = 1 }

        let hotKeyID = EventHotKeyID(signature: signature, id: numericID)
        var hotKeyRef: EventHotKeyRef?
        let status = RegisterEventHotKey(
            rule.keyCode,
            rule.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )

        guard status == noErr, let hotKeyRef else {
            NSLog("[Autoshift] Failed to register hotkey \(rule.displayString), status=\(status)")
            return nil
        }
        return (numericID, hotKeyRef)
    }

    private func installHandler() {
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        let callback: EventHandlerUPP = { _, eventRef, userData in
            guard let eventRef, let userData else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                eventRef,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard status == noErr else { return status }

            let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
            guard hotKeyID.signature == manager.signature else { return OSStatus(eventNotHandledErr) }
            let id = hotKeyID.id
            Task { @MainActor in
                if let ruleUUID = manager.idToRuleUUID[id] {
                    manager.onHotKeyTriggered?(ruleUUID)
                }
            }
            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventSpec,
            selfPtr,
            &eventHandlerRef
        )
    }
}
