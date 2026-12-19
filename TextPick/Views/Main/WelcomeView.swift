import SwiftUI

/// First launch, and whenever Screen Recording permission is missing.
struct WelcomeView: View {
    let model: AppModel
    let permission: ScreenCapturePermission

    var body: some View {
        ScrollView {
            VStack(spacing: 26) {
                CaptureGlyph()

                Text("Capture text from anywhere on your screen.")
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: 16) {
                    WelcomePoint(
                        symbol: "lock",
                        title: "Processed on this Mac",
                        detail: "Recognition happens on-device. Captures are never saved or uploaded."
                    )
                    WelcomePoint(
                        symbol: "rectangle.dashed",
                        title: "Screen Recording permission",
                        detail: "macOS requires it so TextPick can read text shown by other apps."
                    )
                    WelcomePoint(
                        symbol: "keyboard",
                        title: "Always a shortcut away",
                        detail: "Press \(model.hotKey.displayString) in any app to start a capture."
                    )
                }
                .frame(maxWidth: 400, alignment: .leading)

                actions
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 36)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .task {
            // Advance automatically as soon as macOS reports the permission.
            await permission.monitorUntilGranted()
        }
    }

    @ViewBuilder
    private var actions: some View {
        if !permission.hasRequested {
            Button {
                model.requestPermission()
            } label: {
                Text("Allow Screen Capture")
                    .padding(.horizontal, 8)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .accessibilityHint("Shows the macOS Screen Recording permission request.")
        } else {
            VStack(spacing: 14) {
                Label {
                    Text("Turn on **TextPick** in System Settings › Privacy & Security › Screen & System Audio Recording. If macOS asks, choose Quit & Reopen.")
                } icon: {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("Waiting for permission")
                }
                .font(.body)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 400, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    Button("Open System Settings") {
                        permission.openSystemSettings()
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)

                    Button("Quit & Reopen") {
                        model.relaunchApp()
                    }
                    .buttonStyle(.glass)
                    .controlSize(.large)
                    .help("Some versions of macOS apply the permission only after the app restarts.")
                }
            }
        }
    }
}

private struct WelcomePoint: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol)
                .font(.body.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(width: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
