import Foundation

/// The editable text for one review, kept separately for each output mode.
///
/// Generated variants are always derived from the canonical `document`.
/// Edits are stored per mode, so switching modes never feeds already
/// transformed text back into the formatter, and switching back restores
/// exactly what the person typed.
struct ReviewDraft: Equatable, Sendable {
    let document: RecognizedDocument
    private(set) var mode: OutputMode
    private let generated: [OutputMode: String]
    private var edits: [OutputMode: String] = [:]

    init(document: RecognizedDocument, mode: OutputMode) {
        self.document = document
        self.mode = mode
        var generated: [OutputMode: String] = [:]
        for mode in OutputMode.allCases {
            generated[mode] = TextFormatter.format(document, as: mode)
        }
        self.generated = generated
    }

    /// The text currently shown in the editor, including any edits.
    var text: String {
        get { edits[mode] ?? generatedText(for: mode) }
        set {
            if newValue == generatedText(for: mode) {
                edits[mode] = nil
            } else {
                edits[mode] = newValue
            }
        }
    }

    var isEdited: Bool { edits[mode] != nil }

    func generatedText(for mode: OutputMode) -> String {
        generated[mode] ?? ""
    }

    mutating func switchMode(to newMode: OutputMode) {
        mode = newMode
    }

    /// Discards edits made in the current mode.
    mutating func revertEdits() {
        edits[mode] = nil
    }
}

/// Lightweight counts shown in the review header.
struct TextStatistics: Equatable, Sendable {
    var characters: Int
    var words: Int
    var lines: Int

    init(_ text: String) {
        characters = text.count
        var words = 0
        text.enumerateSubstrings(in: text.startIndex..., options: [.byWords, .substringNotRequired]) { _, _, _, _ in
            words += 1
        }
        self.words = words
        lines = text.isEmpty ? 0 : text.split(separator: "\n", omittingEmptySubsequences: true).count
    }

    var summary: String {
        [
            Self.format(lines, "line", "lines"),
            Self.format(words, "word", "words"),
            Self.format(characters, "character", "characters")
        ].joined(separator: " · ")
    }

    private static func format(_ count: Int, _ singular: String, _ plural: String) -> String {
        "\(count.formatted()) \(count == 1 ? singular : plural)"
    }
}
