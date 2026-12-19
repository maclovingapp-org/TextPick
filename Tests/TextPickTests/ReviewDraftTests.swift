import AppKit
import Testing
@testable import TextPick

@Suite("Review editing and output modes")
struct ReviewDraftTests {
    private let document = RecognizedDocument(lines: [
        line("Recognition happens entirely on your", y: 0.10, width: 0.80),
        line("Mac, so captures stay private.", y: 0.16),
        line("Nothing is uploaded.", y: 0.30, paragraph: true)
    ])

    private var linesText: String {
        "Recognition happens entirely on your\nMac, so captures stay private.\n\nNothing is uploaded."
    }

    private var paragraphsText: String {
        "Recognition happens entirely on your Mac, so captures stay private.\n\nNothing is uploaded."
    }

    @Test("Switching modes is reversible and always derives from the canonical result")
    func reversibleSwitching() {
        var draft = ReviewDraft(document: document, mode: .preserveLines)
        #expect(draft.text == linesText)
        draft.switchMode(to: .combineParagraphs)
        #expect(draft.text == paragraphsText)
        draft.switchMode(to: .preserveLines)
        #expect(draft.text == linesText)
        draft.switchMode(to: .combineParagraphs)
        draft.switchMode(to: .combineParagraphs)
        #expect(draft.text == paragraphsText)
        #expect(draft.document == document)
    }

    @Test("Edits are kept per mode and restored when switching back")
    func editsSurviveModeSwitches() {
        var draft = ReviewDraft(document: document, mode: .preserveLines)
        draft.text = "Edited by hand"
        #expect(draft.isEdited)

        draft.switchMode(to: .combineParagraphs)
        #expect(draft.text == paragraphsText)
        #expect(!draft.isEdited)

        draft.switchMode(to: .preserveLines)
        #expect(draft.text == "Edited by hand")
    }

    @Test("Typing back the original text clears the edited state; revert discards edits")
    func revertAndClean() {
        var draft = ReviewDraft(document: document, mode: .combineParagraphs)
        draft.text += " More."
        #expect(draft.isEdited)
        draft.text = paragraphsText
        #expect(!draft.isEdited)

        draft.text = "Changed"
        draft.revertEdits()
        #expect(draft.text == paragraphsText)
        #expect(!draft.isEdited)
    }

    @Test("Copy uses the current edited text, not the generated value")
    @MainActor
    func copyUsesEditedText() {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("TextPickTests-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        let clipboard = ClipboardService(pasteboard: pasteboard)

        let session = ReviewSession(document: document, mode: .preserveLines, preview: nil)
        session.mode = .combineParagraphs
        session.text = "Edited: café 👋\nلا بأس"
        #expect(clipboard.copy(session.text))
        #expect(clipboard.currentString() == "Edited: café 👋\nلا بأس")

        session.mode = .preserveLines
        #expect(clipboard.copy(session.text))
        #expect(clipboard.currentString() == linesText)
    }

    @Test("Statistics count lines, words, and characters")
    func statistics() {
        let stats = TextStatistics("Hello there\n\nGeneral Kenobi")
        #expect(stats.lines == 2)
        #expect(stats.words == 4)
        #expect(stats.characters == 27)
        #expect(TextStatistics("👋🏽 café").characters == 6)
        #expect(TextStatistics("").summary == "0 lines · 0 words · 0 characters")
        #expect(TextStatistics("one").summary == "1 line · 1 word · 3 characters")
    }
}
