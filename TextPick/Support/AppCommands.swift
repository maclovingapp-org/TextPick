import MaclovingOnboarding
import SwiftUI

/// Menu bar commands. They route to the single app model, since the app has one main window.
struct AppCommands: Commands {
    let model: AppModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button(model.hasResult ? "Capture Again" : "New Capture") {
                model.startCapture()
            }
            .keyboardShortcut("n")

            Button("Cancel Capture") {
                model.cancelCapture()
            }
            .keyboardShortcut(".", modifiers: .command)
            .disabled(!model.isCaptureInProgress)
        }

        CommandGroup(after: .pasteboard) {
            Divider()
            Button("Copy Text") {
                model.copyResult()
            }
            .keyboardShortcut("c", modifiers: [.command, .shift])
            .disabled(!model.canCopy)

            Button("Revert to Recognized Text") {
                model.revertEdits()
            }
            .disabled(!(model.content == .review && model.review?.isEdited == true))
        }

        CommandGroup(before: .toolbar) {
            ForEach(Array(OutputMode.allCases.enumerated()), id: \.element) { index, mode in
                Toggle(mode.title, isOn: Binding(
                    get: { model.review?.mode == mode },
                    set: { if $0 { model.setOutputMode(mode) } }
                ))
                .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                .disabled(model.content != .review)
            }

            Toggle("Show Captured Image", isOn: Binding(
                get: { model.isPreviewInspectorPresented },
                set: { model.isPreviewInspectorPresented = $0 }
            ))
            .keyboardShortcut("i", modifiers: [.command, .option])
            .disabled(model.content != .review)

            Divider()

            Button("Bigger Text") { model.adjustEditorFontSize(by: 1) }
                .keyboardShortcut("+", modifiers: .command)
            Button("Smaller Text") { model.adjustEditorFontSize(by: -1) }
                .keyboardShortcut("-", modifiers: .command)
            Button("Actual Size") { model.resetEditorFontSize() }
                .keyboardShortcut("0", modifiers: [.command, .option])

            Divider()
        }

        CommandGroup(after: .help) {
            // Reopens the first-run onboarding (Help › Welcome to TextPick).
            Button(MaclovingOnboarding.welcomeTitle) {
                MaclovingOnboarding.show { TextPickOnboarding.pages(model: model) }
            }
        }

        CommandGroup(before: .windowList) {
            Button("Show TextPick") {
                model.showMainWindow()
            }
            .keyboardShortcut("0", modifiers: .command)
            Divider()
        }
    }
}
