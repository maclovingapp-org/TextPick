import CoreGraphics
import Testing
@testable import TextPick

@Suite("Output formatting")
struct TextFormatterTests {
    /// A two-paragraph document: the first paragraph wraps across three lines.
    private var article: RecognizedDocument {
        RecognizedDocument(lines: [
            line("The quick brown fox jumps over the", y: 0.10, width: 0.78),
            line("lazy dog while the cat watches from", y: 0.16, width: 0.79),
            line("the fence.", y: 0.22),
            line("A second paragraph.", y: 0.36, paragraph: true)
        ])
    }

    @Test("Preserve Lines keeps every line break and the blank line between paragraphs")
    func preserveLines() {
        #expect(TextFormatter.format(article, as: .preserveLines) == """
        The quick brown fox jumps over the
        lazy dog while the cat watches from
        the fence.

        A second paragraph.
        """)
    }

    @Test("Combine Paragraphs joins wrapped lines and keeps blank-line breaks")
    func combineParagraphs() {
        #expect(TextFormatter.format(article, as: .combineParagraphs) == """
        The quick brown fox jumps over the lazy dog while the cat watches from the fence.

        A second paragraph.
        """)
    }

    @Test("A short line that did not reach the right edge keeps its line break")
    func shortLinesAreNotJoined() {
        let document = RecognizedDocument(lines: [
            line("Jane Appleseed", y: 0.10),
            line("1 Infinite Loop, Cupertino, California", y: 0.16, width: 0.80)
        ])
        #expect(TextFormatter.combineParagraphs(document) == "Jane Appleseed\n1 Infinite Loop, Cupertino, California")
    }

    @Test("List items stay on their own lines, but their wrapped continuations are joined")
    func listItems() {
        let document = RecognizedDocument(lines: [
            line("• Buy oat milk and a fresh loaf of", y: 0.10, width: 0.80),
            line("sourdough bread", y: 0.16, x: 0.12),
            line("• Call the bank", y: 0.22),
            line("2. Numbered step", y: 0.28),
            line("b) Lettered step", y: 0.34)
        ])
        #expect(TextFormatter.combineParagraphs(document) == """
        • Buy oat milk and a fresh loaf of sourdough bread
        • Call the bank
        2. Numbered step
        b) Lettered step
        """)
    }

    @Test("A taller heading line is not merged into the body")
    func headingsStaySeparate() {
        let document = RecognizedDocument(lines: [
            line("Getting Started With Screen Capture", y: 0.10, width: 0.80, height: 0.06),
            line("Select any area of the screen to read", y: 0.18, width: 0.80),
            line("its text.", y: 0.24)
        ])
        #expect(TextFormatter.combineParagraphs(document) == """
        Getting Started With Screen Capture
        Select any area of the screen to read its text.
        """)
    }

    @Test("Table rows separated by tabs are never joined")
    func tableRows() {
        let document = RecognizedDocument(lines: [
            line("Item\tPrice", y: 0.10, width: 0.80),
            line("Coffee\t$4", y: 0.16, width: 0.80)
        ])
        #expect(TextFormatter.combineParagraphs(document) == "Item\tPrice\nCoffee\t$4")
    }

    @Test("Code-like captures keep their exact lines in both modes")
    func codeIsNeverReflowed() {
        var document = RecognizedDocument(lines: [
            line("if ready {", y: 0.10, width: 0.80),
            line("start()", y: 0.16, x: 0.14),
            line("}", y: 0.22)
        ], isCodeLike: true)
        document.lines[1].indentation = 4
        let expected = "if ready {\n    start()\n}"
        #expect(TextFormatter.format(document, as: .preserveLines) == expected)
        #expect(TextFormatter.format(document, as: .combineParagraphs) == expected)
    }

    @Test("Wrapped right-to-left lines are joined using the left edge")
    func rightToLeftWrapping() {
        let document = RecognizedDocument(lines: [
            line("זוהי שורה ארוכה שממשיכה", y: 0.10, x: 0.10, width: 0.80, rtl: true),
            line("בשורה הבאה", y: 0.16, x: 0.79, width: 0.11, rtl: true)
        ])
        #expect(TextFormatter.combineParagraphs(document) == "זוהי שורה ארוכה שממשיכה בשורה הבאה")
    }

    @Test("Empty documents format to empty strings")
    func emptyDocument() {
        #expect(TextFormatter.format(.empty, as: .preserveLines).isEmpty)
        #expect(TextFormatter.format(.empty, as: .combineParagraphs).isEmpty)
    }

    @Test("No space is inserted before closing punctuation", arguments: [
        ("Hello", ", world", "Hello, world"),
        ("Is that so", "?", "Is that so?"),
        ("(see", "above)", "(see above)"),
        ("growth of 12", "% this year", "growth of 12% this year"),
        ("He paused", "… then left", "He paused… then left")
    ])
    func closingPunctuation(left: String, right: String, expected: String) {
        #expect(TextFormatter.joinWrapped(left, right) == expected)
    }

    @Test("No space is inserted after opening punctuation or line-end dashes", arguments: [
        ("He said (", "quietly)", "He said (quietly)"),
        ("“", "Quoted”", "“Quoted”"),
        ("https://example.com/", "path", "https://example.com/path"),
        ("state-of-the-", "art", "state-of-the-art"),
        ("COVID-", "19", "COVID-19"),
        ("co\u{00AD}", "operate", "cooperate"),
        ("wait—", "what", "wait—what")
    ])
    func openingPunctuationAndHyphens(left: String, right: String, expected: String) {
        #expect(TextFormatter.joinWrapped(left, right) == expected)
    }

    @Test("Scripts written without spaces are joined directly; Korean keeps its spaces", arguments: [
        ("日本語の", "テキスト", "日本語のテキスト"),
        ("中文文本", "继续", "中文文本继续"),
        ("ภาษา", "ไทย", "ภาษาไทย"),
        ("これは。", "Apple", "これは。Apple"),
        ("안녕하세요", "세계", "안녕하세요 세계")
    ])
    func scriptAwareJoining(left: String, right: String, expected: String) {
        #expect(TextFormatter.joinWrapped(left, right) == expected)
    }

    @Test("Joining trims only the spaces at the seam")
    func trimsOnlyAtSeam() {
        #expect(TextFormatter.joinWrapped("a  b  ", "  c  d") == "a  b c  d")
    }
}
