import AppKit
import Carbon.HIToolbox

/// Why a shortcut could not be used.
enum HotKeyProblem: Equatable, Sendable {
    case needsModifiers
    case reservedBySystem
    case inUseByAnotherApp
    case registrationFailed(OSStatus)

    var message: String {
        switch self {
        case .needsModifiers:
            "Use at least two modifier keys, such as ⌘⇧, or a function key."
        case .reservedBySystem:
            "macOS already uses this shortcut. Choose another, or turn it off in System Settings › Keyboard › Keyboard Shortcuts."
        case .inUseByAnotherApp:
            "Another app is already using this shortcut. Choose a different one."
        case .registrationFailed(let status):
            "macOS couldn’t register this shortcut (error \(status))."
        }
    }
}

/// Registers one system-wide hot key through the Carbon Event Manager,
/// which remains the supported way to receive a global shortcut without
/// Accessibility or Input Monitoring permission.
@MainActor
final class GlobalHotKeyService {
    private static let signature: OSType = 0x5458_504B // 'TXPK'

    var onPress: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private(set) var registered: HotKey?

    /// Checks a shortcut without registering it.
    static func validate(_ hotKey: HotKey) -> HotKeyProblem? {
        if !hotKey.isFunctionKey && hotKey.modifierCount < 2 { return .needsModifiers }
        if isReservedBySystem(hotKey) { return .reservedBySystem }
        return nil
    }

    /// Replaces the current registration. On failure, the previous shortcut stays active.
    @discardableResult
    func register(_ hotKey: HotKey) -> HotKeyProblem? {
        if let problem = Self.validate(hotKey) { return problem }
        installHandlerIfNeeded()

        let previous = registered
        unregisterHotKey()

        var newRef: EventHotKeyRef?
        let identifier = EventHotKeyID(signature: Self.signature, id: 1)
        let status = RegisterEventHotKey(hotKey.keyCode, hotKey.modifiers, identifier, GetApplicationEventTarget(), 0, &newRef)

        guard status == noErr, let newRef else {
            Log.hotKey.error("RegisterEventHotKey failed: \(status)")
            if let previous { _ = reRegister(previous) }
            return status == OSStatus(eventHotKeyExistsErr) ? .inUseByAnotherApp : .registrationFailed(status)
        }
        hotKeyRef = newRef
        registered = hotKey
        return nil
    }

    /// Temporarily stops listening (for example while recording a new shortcut).
    func suspend() {
        unregisterHotKey(keepingRecord: true)
    }

    func resume() {
        guard hotKeyRef == nil, let registered else { return }
        _ = reRegister(registered)
    }

    func invalidate() {
        unregisterHotKey()
        if let handlerRef {
            RemoveEventHandler(handlerRef)
            self.handlerRef = nil
        }
        onPress = nil
    }

    isolated deinit {
        invalidate()
    }

    // MARK: - Private

    private func reRegister(_ hotKey: HotKey) -> Bool {
        var ref: EventHotKeyRef?
        let identifier = EventHotKeyID(signature: Self.signature, id: 1)
        let status = RegisterEventHotKey(hotKey.keyCode, hotKey.modifiers, identifier, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else { return false }
        hotKeyRef = ref
        registered = hotKey
        return true
    }

    private func unregisterHotKey(keepingRecord: Bool = false) {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if !keepingRecord { registered = nil }
    }

    private func installHandlerIfNeeded() {
        guard handlerRef == nil else { return }
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        // The handler is removed in `invalidate()`, so an unretained reference cannot outlive `self`.
        let context = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            var identifier = EventHotKeyID()
            let status = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &identifier
            )
            guard status == noErr, identifier.signature == GlobalHotKeyService.signature else {
                return OSStatus(eventNotHandledErr)
            }
            let service = Unmanaged<GlobalHotKeyService>.fromOpaque(userData).takeUnretainedValue()
            // Carbon delivers application events on the main thread.
            MainActor.assumeIsolated {
                service.onPress?()
            }
            return noErr
        }, 1, &eventType, context, &handlerRef)
        if status != noErr {
            Log.hotKey.error("InstallEventHandler failed: \(status)")
        }
    }

    /// Compares against the enabled shortcuts in System Settings › Keyboard Shortcuts.
    private static func isReservedBySystem(_ hotKey: HotKey) -> Bool {
        var unmanaged: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&unmanaged) == noErr,
              let entries = unmanaged?.takeRetainedValue() as? [[String: Any]] else { return false }
        return entries.contains { entry in
            guard (entry["kHISymbolicHotKeyEnabled"] as? Bool) == true,
                  let code = entry["kHISymbolicHotKeyCode"] as? Int,
                  let modifiers = entry["kHISymbolicHotKeyModifiers"] as? Int else { return false }
            return UInt32(code) == hotKey.keyCode
                && UInt32(modifiers) & HotKey.supportedModifierMask == hotKey.modifiers
        }
    }
}
