import AppKit
import Testing
@testable import TextPick

/// Runs real Vision recognition on rendered text, end to end through line assembly and formatting.
@Suite("On-device recognition")
struct RecognitionIntegrationTests {
    @Test("Rendered text is recognized, ordered, and formatted in both modes")
    func recognizesRenderedParagraphs() async throws {
        let image = try #require(Self.render(lines: [
            "TextPick reads all of the visible text inside",
            "any area you select on the screen.",
            "",
            "Second paragraph here."
        ]))

        let fragments = try await TextRecognitionService().recognize(image, options: .init())
        let document = LineAssembler().assemble(fragments)
        let lines = TextFormatter.format(document, as: .preserveLines)
        let paragraphs = TextFormatter.format(document, as: .combineParagraphs)

        #expect(lines == """
        TextPick reads all of the visible text inside
        any area you select on the screen.

        Second paragraph here.
        """)
        #expect(paragraphs == """
        TextPick reads all of the visible text inside any area you select on the screen.

        Second paragraph here.
        """)
    }

    @Test("A blank image produces an empty result rather than an error")
    func blankImage() async throws {
        let image = try #require(Self.render(lines: [""]))
        let fragments = try await TextRecognitionService().recognize(image, options: .init())
        #expect(LineAssembler().assemble(fragments).isEmpty)
    }

    /// Draws black system-font text on white at 2×, like a Retina capture.
    static func render(lines: [String], width: Int = 1400) -> CGImage? {
        let lineHeight = 64
        let height = lines.count * lineHeight + 80
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.setFillColor(.white)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))

        let graphics = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 40),
            .foregroundColor: NSColor.black
        ]
        for (index, text) in lines.enumerated() {
            let y = height - 40 - (index + 1) * lineHeight + 14
            NSAttributedString(string: text, attributes: attributes).draw(at: CGPoint(x: 40, y: y))
        }
        NSGraphicsContext.restoreGraphicsState()
        return context.makeImage()
    }
}
