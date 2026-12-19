import SwiftUI

/// Shown only when recognition takes long enough to notice.
struct RecognizingView: View {
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            ProgressView()
                .controlSize(.regular)
            Text("Recognizing text…")
                .font(.headline)
                .foregroundStyle(.secondary)
            Button("Cancel", action: onCancel)
                .keyboardShortcut(.cancelAction)
                .buttonStyle(.glass)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Recognizing text")
    }
}

/// The capture worked but Vision found nothing readable.
struct NoTextView: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 18) {
            ContentUnavailableView {
                Label("No Text Found", systemImage: "text.magnifyingglass")
            } description: {
                Text("Nothing readable was detected in that area. Try a larger selection, or text with more contrast.")
            } actions: {
                Button {
                    model.startCapture()
                } label: {
                    Label("Capture Again", systemImage: "text.viewfinder")
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
            .fixedSize(horizontal: false, vertical: true)

            if let preview = model.noTextPreview {
                CapturedImageView(preview: preview)
                    .frame(maxWidth: 360, maxHeight: 160)
                    .padding(.horizontal, 32)
            }
        }
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// An actionable explanation of what went wrong.
struct FailureView: View {
    let error: CaptureError
    let model: AppModel

    var body: some View {
        ContentUnavailableView {
            Label(error.title, systemImage: error.symbolName)
        } description: {
            Text(error.message)
        } actions: {
            HStack(spacing: 10) {
                if error == .permissionDenied {
                    Button("Open System Settings") {
                        model.permission.openSystemSettings()
                    }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
                    Button("Quit & Reopen") {
                        model.relaunchApp()
                    }
                    .buttonStyle(.glass)
                } else {
                    Button("Try Again") {
                        model.dismissFailure()
                        model.startCapture()
                    }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
                }
                Button(model.hasResult ? "Back to Result" : "Dismiss") {
                    model.dismissFailure()
                }
                .buttonStyle(.glass)
                .keyboardShortcut(.cancelAction)
            }
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
