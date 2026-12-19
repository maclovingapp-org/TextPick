import AppKit
import Carbon.HIToolbox
import SwiftUI

/// A global keyboard shortcut expressed the way the Carbon hot key API expects it.
struct HotKey: Equatable, Codable, Sendable {
    var keyCode: UInt32
    /// Carbon modifier mask (`cmdKey`, `shiftKey`, `optionKey`, `controlKey`).
    var modifiers: UInt32

    static let `default` = HotKey(keyCode: UInt32(kVK_ANSI_2), modifiers: UInt32(cmdKey | shiftKey))

    static let supportedModifierMask = UInt32(cmdKey | shiftKey | optionKey | controlKey)

    init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers & Self.supportedModifierMask
    }

    init(keyCode: UInt16, modifierFlags: NSEvent.ModifierFlags) {
        var carbon: UInt32 = 0
        let flags = modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags.contains(.command) { carbon |= UInt32(cmdKey) }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey) }
        if flags.contains(.option) { carbon |= UInt32(optionKey) }
        if flags.contains(.control) { carbon |= UInt32(controlKey) }
        self.init(keyCode: UInt32(keyCode), modifiers: carbon)
    }

    var modifierCount: Int {
        [cmdKey, shiftKey, optionKey, controlKey].filter { modifiers & UInt32($0) != 0 }.count
    }

    var isFunctionKey: Bool { KeyNames.functionKeyCodes.contains(Int(keyCode)) }

    /// Modifier glyphs in the standard macOS order, followed by the key.
    var keyCapLabels: [String] {
        var labels: [String] = []
        if modifiers & UInt32(controlKey) != 0 { labels.append("⌃") }
        if modifiers & UInt32(optionKey) != 0 { labels.append("⌥") }
        if modifiers & UInt32(shiftKey) != 0 { labels.append("⇧") }
        if modifiers & UInt32(cmdKey) != 0 { labels.append("⌘") }
        labels.append(KeyNames.displayName(for: keyCode))
        return labels
    }

    var displayString: String { keyCapLabels.joined() }

    /// Spoken form, e.g. "Command Shift 2".
    var accessibilityLabel: String {
        var words: [String] = []
        if modifiers & UInt32(controlKey) != 0 { words.append("Control") }
        if modifiers & UInt32(optionKey) != 0 { words.append("Option") }
        if modifiers & UInt32(shiftKey) != 0 { words.append("Shift") }
        if modifiers & UInt32(cmdKey) != 0 { words.append("Command") }
        words.append(KeyNames.spokenName(for: keyCode))
        return words.joined(separator: " ")
    }

    /// The equivalent SwiftUI shortcut, used to show the hot key in menus.
    var menuShortcut: KeyboardShortcut? {
        guard let key = KeyNames.keyEquivalent(for: keyCode) else { return nil }
        var eventModifiers: SwiftUI.EventModifiers = []
        if modifiers & UInt32(cmdKey) != 0 { eventModifiers.insert(.command) }
        if modifiers & UInt32(shiftKey) != 0 { eventModifiers.insert(.shift) }
        if modifiers & UInt32(optionKey) != 0 { eventModifiers.insert(.option) }
        if modifiers & UInt32(controlKey) != 0 { eventModifiers.insert(.control) }
        return KeyboardShortcut(key, modifiers: eventModifiers)
    }
}

/// Human-readable names for virtual key codes.
enum KeyNames {
    static let functionKeyCodes: Set<Int> = [
        kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
        kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20
    ]

    private static let special: [Int: (glyph: String, spoken: String)] = [
        kVK_Return: ("↩", "Return"),
        kVK_Tab: ("⇥", "Tab"),
        kVK_Space: ("Space", "Space"),
        kVK_Delete: ("⌫", "Delete"),
        kVK_ForwardDelete: ("⌦", "Forward Delete"),
        kVK_Escape: ("⎋", "Escape"),
        kVK_LeftArrow: ("←", "Left Arrow"),
        kVK_RightArrow: ("→", "Right Arrow"),
        kVK_UpArrow: ("↑", "Up Arrow"),
        kVK_DownArrow: ("↓", "Down Arrow"),
        kVK_Home: ("↖", "Home"),
        kVK_End: ("↘", "End"),
        kVK_PageUp: ("⇞", "Page Up"),
        kVK_PageDown: ("⇟", "Page Down"),
        kVK_F1: ("F1", "F1"), kVK_F2: ("F2", "F2"), kVK_F3: ("F3", "F3"), kVK_F4: ("F4", "F4"),
        kVK_F5: ("F5", "F5"), kVK_F6: ("F6", "F6"), kVK_F7: ("F7", "F7"), kVK_F8: ("F8", "F8"),
        kVK_F9: ("F9", "F9"), kVK_F10: ("F10", "F10"), kVK_F11: ("F11", "F11"), kVK_F12: ("F12", "F12"),
        kVK_F13: ("F13", "F13"), kVK_F14: ("F14", "F14"), kVK_F15: ("F15", "F15"), kVK_F16: ("F16", "F16"),
        kVK_F17: ("F17", "F17"), kVK_F18: ("F18", "F18"), kVK_F19: ("F19", "F19"), kVK_F20: ("F20", "F20")
    ]

    static func displayName(for keyCode: UInt32) -> String {
        if let entry = special[Int(keyCode)] { return entry.glyph }
        return layoutCharacter(for: keyCode)?.uppercased() ?? "#\(keyCode)"
    }

    static func spokenName(for keyCode: UInt32) -> String {
        if let entry = special[Int(keyCode)] { return entry.spoken }
        return layoutCharacter(for: keyCode)?.uppercased() ?? "Key \(keyCode)"
    }

    static func keyEquivalent(for keyCode: UInt32) -> KeyEquivalent? {
        switch Int(keyCode) {
        case kVK_Return: return .return
        case kVK_Tab: return .tab
        case kVK_Space: return .space
        case kVK_Delete: return .delete
        case kVK_ForwardDelete: return .deleteForward
        case kVK_Escape: return .escape
        case kVK_LeftArrow: return .leftArrow
        case kVK_RightArrow: return .rightArrow
        case kVK_UpArrow: return .upArrow
        case kVK_DownArrow: return .downArrow
        case kVK_Home: return .home
        case kVK_End: return .end
        case kVK_PageUp: return .pageUp
        case kVK_PageDown: return .pageDown
        default:
            if let index = functionKeyIndex(keyCode),
               let scalar = Unicode.Scalar(UInt32(NSF1FunctionKey) + UInt32(index)) {
                return KeyEquivalent(Character(scalar))
            }
            guard let character = layoutCharacter(for: keyCode)?.lowercased().first else { return nil }
            return KeyEquivalent(character)
        }
    }

    private static func functionKeyIndex(_ keyCode: UInt32) -> Int? {
        let ordered = [kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
                       kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20]
        return ordered.firstIndex(of: Int(keyCode))
    }

    /// The character the key produces on the current keyboard layout, without modifiers.
    static func layoutCharacter(for keyCode: UInt32) -> String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let rawLayout = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else {
            return nil
        }
        let layoutData = Unmanaged<CFData>.fromOpaque(rawLayout).takeUnretainedValue() as Data
        return layoutData.withUnsafeBytes { buffer -> String? in
            guard let layout = buffer.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return nil }
            var deadKeyState: UInt32 = 0
            var characters = [UniChar](repeating: 0, count: 4)
            var length = 0
            let status = UCKeyTranslate(
                layout,
                UInt16(keyCode),
                UInt16(kUCKeyActionDisplay),
                0,
                UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit),
                &deadKeyState,
                characters.count,
                &length,
                &characters
            )
            guard status == noErr, length > 0 else { return nil }
            let string = String(utf16CodeUnits: characters, count: length)
            return string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : string
        }
    }
}
