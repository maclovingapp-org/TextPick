import MaclovingKit
import SwiftUI

@main
struct TextPickApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage(PreferenceKey.showsMenuBarExtra) private var showsMenuBarExtra = true
    @StateObject private var macloving = Macloving(appSlug: "textpick")

    var body: some Scene {
        Settings {
            #if DEBUG
            SettingsView(model: appDelegate.model, category: UITestHooks.settingsCategory, query: UITestHooks.settingsQuery)
            #else
            SettingsView(model: appDelegate.model)
            #endif
        }
        .commands {
            AppCommands(model: appDelegate.model)
            MaclovingCommands(macloving: macloving)
        }

        MenuBarExtra(isInserted: AppDelegate.isHostingTests ? .constant(false) : $showsMenuBarExtra) {
            MenuBarMenu(model: appDelegate.model)
        } label: {
            Image(systemName: "text.viewfinder")
                .accessibilityLabel("TextPick")
        }
        .menuBarExtraStyle(.menu)
    }
}
