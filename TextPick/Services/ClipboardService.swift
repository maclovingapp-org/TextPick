import AppKit

/// Writes plain text to a pasteboard.
@MainActor
struct ClipboardService {
    var pasteboard: NSPasteboard = .general

    @discardableResult
    func copy(_ text: String) -> Bool {
        pasteboard.clearContents()
        return pasteboard.setString(text, forType: .string)
    }

    func currentString() -> String? {
        pasteboard.string(forType: .string)
    }
}
