import CoreGraphics
@testable import TextPick

/// A fragment whose width is proportional to its length (0.01 per character by default).
func fragment(
    _ text: String,
    x: CGFloat,
    y: CGFloat,
    width: CGFloat? = nil,
    height: CGFloat = 0.04,
    rtl: Bool? = nil
) -> TextFragment {
    TextFragment(
        text: text,
        bounds: CGRect(x: x, y: y, width: width ?? CGFloat(text.count) * 0.01, height: height),
        isRightToLeft: rtl
    )
}

/// A recognized line for formatter tests.
func line(
    _ text: String,
    y: CGFloat,
    x: CGFloat = 0.1,
    width: CGFloat? = nil,
    height: CGFloat = 0.04,
    paragraph: Bool = false,
    rtl: Bool = false
) -> RecognizedLine {
    RecognizedLine(
        text: text,
        bounds: CGRect(x: x, y: y, width: width ?? CGFloat(text.count) * 0.01, height: height),
        startsParagraph: paragraph,
        isRightToLeft: rtl
    )
}
