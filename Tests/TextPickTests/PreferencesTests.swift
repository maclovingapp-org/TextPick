import Foundation
import Testing
@testable import TextPick

@Suite("Preferences")
struct PreferencesTests {
    private func makeDefaults() -> UserDefaults {
        let name = "TextPickTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test("Auto-copy is off by default and reads the chosen format")
    func autoCopyMode() {
        let defaults = makeDefaults()
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.autoCopyMode == nil)

        defaults.set(OutputMode.combineParagraphs.rawValue, forKey: PreferenceKey.autoCopyMode)
        #expect(preferences.autoCopyMode == .combineParagraphs)

        defaults.set("", forKey: PreferenceKey.autoCopyMode)
        #expect(preferences.autoCopyMode == nil)
    }

    @Test("Defaults: Preserve Lines, keep window open, automatic language detection")
    func defaultsAreConservative() {
        let preferences = Preferences(defaults: makeDefaults())
        #expect(preferences.defaultOutputMode == .preserveLines)
        #expect(!preferences.closesWindowAfterCopy)
        #expect(preferences.detectsLanguageAutomatically)
        #expect(preferences.hotKey == .default)
        #expect(preferences.playsCaptureSound)
    }

    @Test("Preferred languages round-trip in priority order")
    func languageEncoding() {
        let stored = Preferences.encodeLanguages(["fr-Latn-FR", "en-Latn-US"])
        #expect(Preferences.decodeLanguages(stored) == ["fr-Latn-FR", "en-Latn-US"])
        #expect(Preferences.decodeLanguages("").isEmpty)
    }
}
