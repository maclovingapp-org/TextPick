import Foundation

/// UserDefaults keys shared by `@AppStorage` in views and by non-view code.
enum PreferenceKey {
    static let defaultOutputMode = "defaultOutputMode"
    static let closeWindowAfterCopy = "closeWindowAfterCopy"
    static let playsCaptureSound = "playsCaptureSound"
    /// Empty when off, otherwise an `OutputMode` raw value.
    static let autoCopyMode = "autoCopyMode"
    static let detectsLanguageAutomatically = "detectsLanguageAutomatically"
    static let preferredLanguages = "preferredRecognitionLanguages"
    static let showsMenuBarExtra = "showsMenuBarExtra"
    static let editorFontSize = "editorFontSize"
    static let hotKeyCode = "hotKeyCode"
    static let hotKeyModifiers = "hotKeyModifiers"
    static let didRequestScreenCapture = "didRequestScreenCapture"
}

/// A read/write view of the persisted preferences for code outside SwiftUI views.
struct Preferences {
    static let defaultEditorFontSize = 14.0
    static let editorFontSizeRange = 11.0...28.0

    var defaults: UserDefaults = .standard

    var defaultOutputMode: OutputMode {
        defaults.string(forKey: PreferenceKey.defaultOutputMode).flatMap(OutputMode.init(rawValue:)) ?? .preserveLines
    }

    var closesWindowAfterCopy: Bool {
        defaults.bool(forKey: PreferenceKey.closeWindowAfterCopy)
    }

    var playsCaptureSound: Bool {
        defaults.object(forKey: PreferenceKey.playsCaptureSound) as? Bool ?? true
    }

    /// The format to copy in as soon as text is recognized, or `nil` when auto-copy is off.
    var autoCopyMode: OutputMode? {
        defaults.string(forKey: PreferenceKey.autoCopyMode).flatMap(OutputMode.init(rawValue:))
    }

    var detectsLanguageAutomatically: Bool {
        defaults.object(forKey: PreferenceKey.detectsLanguageAutomatically) as? Bool ?? true
    }

    /// BCP 47 identifiers in priority order.
    var preferredLanguageIdentifiers: [String] {
        Self.decodeLanguages(defaults.string(forKey: PreferenceKey.preferredLanguages) ?? "")
    }

    var hotKey: HotKey {
        get {
            guard defaults.object(forKey: PreferenceKey.hotKeyCode) != nil else { return .default }
            return HotKey(
                keyCode: UInt32(defaults.integer(forKey: PreferenceKey.hotKeyCode)),
                modifiers: UInt32(defaults.integer(forKey: PreferenceKey.hotKeyModifiers))
            )
        }
        nonmutating set {
            defaults.set(Int(newValue.keyCode), forKey: PreferenceKey.hotKeyCode)
            defaults.set(Int(newValue.modifiers), forKey: PreferenceKey.hotKeyModifiers)
        }
    }

    var editorFontSize: Double {
        get {
            let value = defaults.double(forKey: PreferenceKey.editorFontSize)
            return value == 0 ? Self.defaultEditorFontSize : value
        }
        nonmutating set {
            let clamped = min(max(newValue, Self.editorFontSizeRange.lowerBound), Self.editorFontSizeRange.upperBound)
            defaults.set(clamped, forKey: PreferenceKey.editorFontSize)
        }
    }

    var didRequestScreenCapture: Bool {
        get { defaults.bool(forKey: PreferenceKey.didRequestScreenCapture) }
        nonmutating set { defaults.set(newValue, forKey: PreferenceKey.didRequestScreenCapture) }
    }

    static func encodeLanguages(_ identifiers: [String]) -> String {
        identifiers.joined(separator: ",")
    }

    static func decodeLanguages(_ stored: String) -> [String] {
        stored.split(separator: ",").map(String.init).filter { !$0.isEmpty }
    }
}
