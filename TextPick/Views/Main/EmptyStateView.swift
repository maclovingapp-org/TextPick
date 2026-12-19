import SwiftUI

/// Shown before the first capture once permission is in place.
struct EmptyStateView: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            VStack(spacing: 22) {
                CaptureGlyph()

                VStack(spacing: 8) {
                    Text("Capture text from anywhere")
                        .font(.title3.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text("Drag over any part of your screen, then review and copy the text it contains.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 360)
                }

                VStack(spacing: 12) {
                    Button {
                        model.startCapture()
                    } label: {
                        Label("Capture Text", systemImage: "text.viewfinder")
                            .padding(.horizontal, 8)
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityHint("Dims the screen so you can select an area.")

                    ShortcutHint(model: model)
                }
            }
            .padding(.horizontal, 32)

            Spacer(minLength: 24)

            PrivacyNote()
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
        }
    }
}

/// "or press ⌘ ⇧ 2", or a pointer to Settings when the shortcut is unavailable.
struct ShortcutHint: View {
    let model: AppModel

    var body: some View {
        if let problem = model.hotKeyProblem {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                Text("\(model.hotKey.displayString) isn’t available. \(problem == .inUseByAnotherApp ? "Another app uses it." : "macOS uses it.")")
                SettingsLink {
                    Text("Change Shortcut…")
                }
                .buttonStyle(.link)
            }
            .font(.body)
            .foregroundStyle(.secondary)
        } else {
            HStack(spacing: 8) {
                Text("or press")
                    .foregroundStyle(.secondary)
                KeyCaps(hotKey: model.hotKey)
                Text("from any app")
                    .foregroundStyle(.secondary)
            }
            .font(.body)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityLabel("Or press \(model.hotKey.accessibilityLabel) from any app")
        }
    }
}
