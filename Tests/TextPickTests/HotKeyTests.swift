import AppKit
import Carbon.HIToolbox
import Testing
@testable import TextPick

@Suite("Global shortcut model")
@MainActor
struct HotKeyTests {
    @Test("The default shortcut is Command-Shift-2")
    func defaultShortcut() {
        #expect(HotKey.default.keyCode == UInt32(kVK_ANSI_2))
        #expect(HotKey.default.modifiers == UInt32(cmdKey | shiftKey))
        #expect(Array(HotKey.default.keyCapLabels.dropLast()) == ["⇧", "⌘"])
        #expect(HotKey.default.accessibilityLabel.hasPrefix("Shift Command"))
    }

    @Test("AppKit modifier flags convert to Carbon modifiers, ignoring Caps Lock and Fn")
    func modifierConversion() {
        let hotKey = HotKey(keyCode: UInt16(kVK_ANSI_T), modifierFlags: [.command, .option, .capsLock, .function])
        #expect(hotKey.modifiers == UInt32(cmdKey | optionKey))
        #expect(hotKey.modifierCount == 2)
    }

    @Test("Shortcuts with fewer than two modifiers are rejected, except function keys")
    func validation() {
        let commandOnly = HotKey(keyCode: UInt32(kVK_ANSI_C), modifiers: UInt32(cmdKey))
        #expect(GlobalHotKeyService.validate(commandOnly) == .needsModifiers)

        let bare = HotKey(keyCode: UInt32(kVK_ANSI_A), modifiers: 0)
        #expect(GlobalHotKeyService.validate(bare) == .needsModifiers)

        let functionKey = HotKey(keyCode: UInt32(kVK_F19), modifiers: 0)
        #expect(functionKey.isFunctionKey)
        #expect(GlobalHotKeyService.validate(functionKey) != .needsModifiers)
    }

    @Test("Shortcuts appear in menus with matching modifiers")
    func menuShortcut() throws {
        let shortcut = try #require(HotKey.default.menuShortcut)
        #expect(shortcut.modifiers == [.command, .shift])
    }

    @Test("Special keys use standard glyphs")
    func specialKeyNames() {
        #expect(KeyNames.displayName(for: UInt32(kVK_Space)) == "Space")
        #expect(KeyNames.displayName(for: UInt32(kVK_F5)) == "F5")
        #expect(KeyNames.spokenName(for: UInt32(kVK_Return)) == "Return")
    }
}
