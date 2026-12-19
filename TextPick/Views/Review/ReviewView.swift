import SwiftUI

/// The focused editor: a slim status row and a large, editable text area.
/// The capture time lives in the top bar; this row shows edits and counts.
struct ReviewView: View {
    @Bindable var session: ReviewSession
    @AppStorage(PreferenceKey.editorFontSize) private var fontSize = Preferences.defaultEditorFontSize
    @State private var focusRequest = 0

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            RecognizedTextEditor(text: $session.text, fontSize: fontSize, focusRequest: focusRequest)
            Divider()
            ReviewStatusRow(session: session)
        }
        .onAppear { focusRequest += 1 }
    }
}

private struct ReviewStatusRow: View {
    let session: ReviewSession

    var body: some View {
        HStack(spacing: 12) {
            Text(session.statistics.summary)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 12)
            if session.isEdited {
                HStack(spacing: 6) {
                    Text("Edited")
                        .foregroundStyle(.secondary)
                    Button("Revert") {
                        session.revertEdits()
                    }
                    .buttonStyle(.link)
                    .help("Discard your edits in this format")
                }
                .fixedSize()
            }
        }
        .font(.subheadline)
        .padding(.horizontal, 14)
        .frame(height: 30)
    }
}
