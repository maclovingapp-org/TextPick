import SwiftUI

/// The concise menu shown from the menu bar icon.
struct MenuBarMenu: View {
    let model: AppModel
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button("Capture Text") {
            // Let the menu finish closing before the overlay appears.
            Task { @MainActor in model.startCapture() }
        }
        .keyboardShortcut(model.hotKeyProblem == nil ? model.hotKey.menuShortcut : nil)

        Button("Show TextPick") {
            model.showMainWindow()
        }

        Divider()

        Button("Settings…") {
            NSApp.activate()
            openSettings()
        }
        .keyboardShortcut(",")

        Divider()

        Button("Quit TextPick") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
