import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Records a new global shortcut. macOS has no built-in shortcut recorder control,
/// so this is a small button that listens for the next key press.
struct ShortcutRecorder: View {
    let model: AppModel

    @State private var isRecording = false
    @State private var monitor: Any?
    @State private var message: String?

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            HStack(spacing: 8) {
                Button {
                    isRecording ? stopRecording() : startRecording()
                } label: {
                    if isRecording {
                        Text("Type a shortcut…")
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 110)
                    } else {
                        KeyCaps(hotKey: model.hotKey, font: .body)
                            .frame(minWidth: 110)
                    }
                }
                .accessibilityLabel(isRecording ? "Recording shortcut" : "Capture shortcut, \(model.hotKey.accessibilityLabel)")
                .accessibilityHint(isRecording ? "Press the new key combination, or Escape to cancel." : "Press to record a new shortcut.")

                if model.hotKey != .default && !isRecording {
                    Button("Reset") {
                        message = model.updateHotKey(.default)?.message
                    }
                    .help("Restore \(HotKey.default.displayString)")
                }
            }
            if let message {
                Text(message)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 280, alignment: .trailing)
            }
        }
        .onDisappear(perform: stopRecording)
    }

    private func startRecording() {
        guard monitor == nil else { return }
        message = nil
        isRecording = true
        // Stop the current shortcut from firing while the person types the new one.
        model.suspendHotKey()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handle(event)
            return nil
        }
    }

    private func handle(_ event: NSEvent) {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        if Int(event.keyCode) == kVK_Escape && flags.isEmpty {
            stopRecording()
            return
        }
        let candidate = HotKey(keyCode: event.keyCode, modifierFlags: event.modifierFlags)
        if let problem = model.updateHotKey(candidate) {
            message = "\(candidate.displayString): \(problem.message)"
            NSSound.beep()
        } else {
            message = nil
        }
        stopRecording()
    }

    private func stopRecording() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
            model.resumeHotKey()
        }
        isRecording = false
    }
}
