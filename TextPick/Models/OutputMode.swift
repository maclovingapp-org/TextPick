import Foundation

/// How recognized text is laid out in the review editor.
enum OutputMode: String, CaseIterable, Identifiable, Sendable {
    /// Keep each recognized line on its own line, exactly as it appeared.
    case preserveLines
    /// Rejoin lines that were wrapped by the source layout into flowing paragraphs.
    case combineParagraphs

    var id: String { rawValue }

    var title: String {
        switch self {
        case .preserveLines: "Preserve Lines"
        case .combineParagraphs: "Combine Paragraphs"
        }
    }

    /// Compact label for segmented controls.
    var shortTitle: String {
        switch self {
        case .preserveLines: "Lines"
        case .combineParagraphs: "Paragraphs"
        }
    }

    var symbolName: String {
        switch self {
        case .preserveLines: "text.alignleft"
        case .combineParagraphs: "text.justify.left"
        }
    }

    var explanation: String {
        switch self {
        case .preserveLines: "Keeps every line break from the captured area."
        case .combineParagraphs: "Joins wrapped lines into paragraphs and keeps lists, headings, and blank lines."
        }
    }
}
