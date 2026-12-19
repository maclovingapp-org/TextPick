import CoreGraphics
import Foundation

/// One run of text reported by Vision.
///
/// `bounds` is normalized to the captured image (0...1 on both axes) with a
/// **top-left** origin, so larger `y` values are lower on screen.
struct TextFragment: Equatable, Sendable {
    var text: String
    var bounds: CGRect
    var confidence: Float
    /// Vision's own direction hint, when it provides one.
    var isRightToLeft: Bool?

    init(text: String, bounds: CGRect, confidence: Float = 1, isRightToLeft: Bool? = nil) {
        self.text = text
        self.bounds = bounds
        self.confidence = confidence
        self.isRightToLeft = isRightToLeft
    }
}

/// A visual line reconstructed from one or more fragments.
struct RecognizedLine: Equatable, Sendable {
    var text: String
    /// Union of the fragment bounds, normalized with a top-left origin.
    var bounds: CGRect
    /// True when a clearly larger vertical gap separates this line from the previous one.
    var startsParagraph: Bool
    /// Leading spaces that reproduce visible indentation. Only set for code-like captures.
    var indentation: Int
    var isRightToLeft: Bool

    init(text: String, bounds: CGRect, startsParagraph: Bool = false, indentation: Int = 0, isRightToLeft: Bool = false) {
        self.text = text
        self.bounds = bounds
        self.startsParagraph = startsParagraph
        self.indentation = indentation
        self.isRightToLeft = isRightToLeft
    }
}

/// The canonical, immutable result of one recognition pass.
///
/// Every formatted variant shown in the editor is derived from this value;
/// it is never rewritten after it is created.
struct RecognizedDocument: Equatable, Sendable {
    var lines: [RecognizedLine]
    /// The capture looks like source code, so line structure and indentation are authoritative.
    var isCodeLike: Bool
    /// Typical width of one character, as a fraction of the image width.
    var characterWidth: CGFloat

    init(lines: [RecognizedLine], isCodeLike: Bool = false, characterWidth: CGFloat = 0.01) {
        self.lines = lines
        self.isCodeLike = isCodeLike
        self.characterWidth = characterWidth
    }

    static let empty = RecognizedDocument(lines: [])

    var isEmpty: Bool {
        lines.allSatisfy { $0.text.allSatisfy(\.isWhitespace) }
    }
}
