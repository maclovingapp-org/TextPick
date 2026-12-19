import AppKit
import SwiftUI

/// The system text view, configured for editing recognized text: comfortable insets,
/// the standard Find bar, undo, and no automatic substitutions that would silently
/// change what was recognized.
struct RecognizedTextEditor: NSViewRepresentable {
    @Binding var text: String
    var fontSize: CGFloat
    /// Incremented by the owner to request keyboard focus.
    var focusRequest: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true

        guard let textView = scrollView.documentView as? NSTextView else { return scrollView }
        textView.delegate = context.coordinator
        textView.drawsBackground = false
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticTextCompletionEnabled = false
        textView.smartInsertDeleteEnabled = false
        // 9 pt plus the 5 pt line-fragment padding puts the text on the top bar's 14 pt leading guide.
        textView.textContainerInset = NSSize(width: 9, height: 14)
        textView.textColor = .textColor
        textView.insertionPointColor = .controlAccentColor
        textView.setAccessibilityLabel("Recognized text")
        textView.setAccessibilityHelp("Edit the text, then copy it with Command-Shift-C.")
        textView.string = text
        apply(fontSize: fontSize, to: textView)
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        context.coordinator.text = $text
        // Only replace the contents when they changed from outside (for example, a mode switch),
        // and never while an input method is composing text.
        if textView.string != text && !textView.hasMarkedText() {
            let selection = textView.selectedRanges
            textView.string = text
            let length = (text as NSString).length
            textView.selectedRanges = selection.map { value in
                let range = value.rangeValue
                return NSValue(range: NSRange(location: min(range.location, length), length: 0))
            }
        }
        apply(fontSize: fontSize, to: textView)
        if context.coordinator.focusRequest != focusRequest {
            context.coordinator.focusRequest = focusRequest
            DispatchQueue.main.async {
                textView.window?.makeFirstResponder(textView)
            }
        }
    }

    private func apply(fontSize: CGFloat, to textView: NSTextView) {
        guard textView.font?.pointSize != fontSize else { return }
        let font = NSFont.systemFont(ofSize: fontSize)
        textView.font = font
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = fontSize * 0.25
        textView.defaultParagraphStyle = paragraph
        textView.typingAttributes = [.font: font, .paragraphStyle: paragraph, .foregroundColor: NSColor.textColor]
        if let storage = textView.textStorage, storage.length > 0 {
            let whole = NSRange(location: 0, length: storage.length)
            storage.addAttributes([.font: font, .paragraphStyle: paragraph], range: whole)
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        var focusRequest = -1

        init(text: Binding<String>) {
            self.text = text
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            text.wrappedValue = textView.string
        }
    }
}
