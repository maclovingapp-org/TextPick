import CoreGraphics
import Testing
@testable import TextPick

@Suite("Reading order and line reconstruction")
struct LineAssemblerTests {
    let assembler = LineAssembler()

    @Test("Fragments are sorted into reading order regardless of Vision's result order")
    func readingOrderIgnoresInputOrder() {
        let shuffled = [
            fragment("Third line", x: 0.1, y: 0.30),
            fragment("line", x: 0.16, y: 0.10),
            fragment("Second line", x: 0.1, y: 0.20),
            fragment("First", x: 0.1, y: 0.10)
        ]
        let document = assembler.assemble(shuffled)
        #expect(document.lines.map(\.text) == ["First line", "Second line", "Third line"])
    }

    @Test("Slightly skewed fragments on one baseline stay on one line")
    func skewedFragmentsShareALine() {
        let document = assembler.assemble([
            fragment("Hello", x: 0.10, y: 0.100),
            fragment("world", x: 0.17, y: 0.112)
        ])
        #expect(document.lines.map(\.text) == ["Hello world"])
    }

    @Test("Stacked fragments that overlap horizontally become separate lines")
    func stackedFragmentsDoNotMerge() {
        let document = assembler.assemble([
            fragment("Upper", x: 0.10, y: 0.100, height: 0.05),
            fragment("Lower", x: 0.10, y: 0.128, height: 0.05)
        ])
        #expect(document.lines.map(\.text) == ["Upper", "Lower"])
    }

    @Test("Right-to-left lines are ordered from the right edge")
    func rightToLeftOrdering() {
        let document = assembler.assemble([
            fragment("עולם", x: 0.20, y: 0.1),
            fragment("שלום", x: 0.26, y: 0.1)
        ])
        #expect(document.lines.first?.text == "שלום עולם")
        #expect(document.lines.first?.isRightToLeft == true)
    }

    @Test("Vision's direction hint takes precedence over script detection")
    func directionHintIsRespected() {
        let document = assembler.assemble([
            fragment("مرحبا", x: 0.20, y: 0.1, rtl: true),
            fragment("123", x: 0.27, y: 0.1, rtl: true)
        ])
        #expect(document.lines.first?.text == "123 مرحبا")
    }

    @Test("Adjacent CJK fragments join without a space")
    func cjkFragmentsJoinWithoutSpace() {
        let document = assembler.assemble([
            fragment("日本語", x: 0.10, y: 0.1),
            fragment("テキスト", x: 0.135, y: 0.1)
        ])
        #expect(document.lines.first?.text == "日本語テキスト")
    }

    @Test("A wide gap between fragments on one line becomes a tab")
    func columnGapBecomesTab() {
        let document = assembler.assemble([
            fragment("Name", x: 0.05, y: 0.1),
            fragment("Value", x: 0.60, y: 0.1)
        ])
        #expect(document.lines.first?.text == "Name\tValue")
    }

    @Test("A gap much larger than normal line spacing starts a paragraph")
    func paragraphBreakDetection() {
        let document = assembler.assemble([
            fragment("One", x: 0.1, y: 0.10),
            fragment("Two", x: 0.1, y: 0.16),
            fragment("Three", x: 0.1, y: 0.22),
            fragment("Four", x: 0.1, y: 0.36)
        ])
        #expect(document.lines.map(\.startsParagraph) == [false, false, false, true])
    }

    @Test("Diacritics, emoji, and interior spacing survive assembly")
    func unicodeIsPreserved() {
        let text = "Café  naïve 👋🏽 Ünïcödé"
        let document = assembler.assemble([fragment("  \(text)\n", x: 0.1, y: 0.1)])
        #expect(document.lines.first?.text == text)
    }

    @Test("No fragments, or only whitespace, produce an empty document")
    func emptyInput() {
        #expect(assembler.assemble([]).isEmpty)
        #expect(assembler.assemble([fragment("   ", x: 0.1, y: 0.1)]).isEmpty)
        #expect(RecognizedDocument.empty.isEmpty)
    }

    @Test("Code keeps its indentation")
    func codeIndentation() {
        let document = assembler.assemble([
            fragment("func greet() {", x: 0.10, y: 0.10),
            fragment("print(\"hi\")", x: 0.14, y: 0.16),
            fragment("}", x: 0.10, y: 0.22)
        ])
        #expect(document.isCodeLike)
        #expect(document.lines.map(\.indentation) == [0, 4, 0])
        #expect(TextFormatter.preserveLines(document) == "func greet() {\n    print(\"hi\")\n}")
    }

    @Test("Prose is not treated as code, and indentation is not invented")
    func proseHasNoIndentation() {
        let document = assembler.assemble([
            fragment("A centered title", x: 0.30, y: 0.10),
            fragment("and a longer line of body text below it.", x: 0.10, y: 0.16)
        ])
        #expect(!document.isCodeLike)
        #expect(document.lines.allSatisfy { $0.indentation == 0 })
    }
}
