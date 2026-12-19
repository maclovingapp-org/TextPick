import CoreGraphics
import Foundation

/// Derives the editor text for each output mode from a `RecognizedDocument`.
///
/// Formatting is deliberately conservative: lines are joined only when the
/// geometry shows the source layout wrapped them, and anything that looks
/// like a list, heading, table row, or code keeps its line break.
enum TextFormatter {
    static func format(_ document: RecognizedDocument, as mode: OutputMode) -> String {
        switch mode {
        case .preserveLines: preserveLines(document)
        case .combineParagraphs: combineParagraphs(document)
        }
    }

    /// Each visual line on its own line, with a blank line between paragraphs.
    static func preserveLines(_ document: RecognizedDocument) -> String {
        var output: [String] = []
        for (index, line) in document.lines.enumerated() {
            if index > 0 && line.startsParagraph { output.append("") }
            output.append(String(repeating: " ", count: line.indentation) + line.text)
        }
        return output.joined(separator: "\n")
    }

    /// Wrapped lines rejoined into paragraphs; paragraph breaks become blank lines.
    static func combineParagraphs(_ document: RecognizedDocument) -> String {
        // Code keeps its exact line structure.
        guard !document.isCodeLike else { return preserveLines(document) }

        let typicalHeight = Statistics.median(document.lines.map(\.bounds.height)) ?? 0
        var paragraphs: [String] = []

        for block in blocks(of: document.lines) {
            let left = block.map(\.bounds.minX).min() ?? 0
            let right = block.map(\.bounds.maxX).max() ?? 0
            var text = block[0].text

            for (previous, line) in zip(block, block.dropFirst()) {
                if shouldJoin(previous, line, blockLeft: left, blockRight: right,
                              characterWidth: document.characterWidth, typicalHeight: typicalHeight) {
                    text = joinWrapped(text, line.text)
                } else {
                    text += "\n" + line.text
                }
            }
            paragraphs.append(text)
        }
        return paragraphs.joined(separator: "\n\n")
    }

    /// Splits lines into runs separated by paragraph gaps.
    static func blocks(of lines: [RecognizedLine]) -> [[RecognizedLine]] {
        var blocks: [[RecognizedLine]] = []
        for line in lines {
            if line.startsParagraph || blocks.isEmpty {
                blocks.append([line])
            } else {
                blocks[blocks.count - 1].append(line)
            }
        }
        return blocks
    }

    /// Whether `line` continues `previous` because the source layout wrapped it.
    static func shouldJoin(
        _ previous: RecognizedLine,
        _ line: RecognizedLine,
        blockLeft: CGFloat,
        blockRight: CGFloat,
        characterWidth: CGFloat,
        typicalHeight: CGFloat
    ) -> Bool {
        if CharacterTraits.isListItem(line.text) { return false }
        if previous.text.contains("\t") || line.text.contains("\t") { return false }

        // A noticeably taller line followed by body text is a heading.
        if typicalHeight > 0,
           previous.bounds.height >= 1.3 * typicalHeight,
           line.bounds.height < 0.85 * previous.bounds.height {
            return false
        }

        // The previous line wrapped only if the next line's first word would not have fit after it.
        let nextWordWidth = CGFloat(firstWordLength(line.text) + 1) * characterWidth
        let slack = 2 * characterWidth
        if previous.isRightToLeft {
            return previous.bounds.minX - nextWordWidth <= blockLeft + slack
        } else {
            return previous.bounds.maxX + nextWordWidth >= blockRight - slack
        }
    }

    /// Joins two wrapped lines with a space only where the script and punctuation call for one.
    static func joinWrapped(_ left: String, _ right: String) -> String {
        let leftTrimmed = String(left.reversed().drop { $0 == " " }.reversed())
        let rightTrimmed = String(right.drop { $0 == " " })
        guard let last = leftTrimmed.last, let first = rightTrimmed.first else {
            return leftTrimmed + rightTrimmed
        }

        // A soft hyphen marks a discretionary break: drop it.
        if last == "\u{00AD}" {
            return String(leftTrimmed.dropLast()) + rightTrimmed
        }
        // Keep hard hyphens, but don't separate the halves ("state-of-the-" + "art").
        if CharacterTraits.hyphens.contains(last),
           let beforeHyphen = leftTrimmed.dropLast().last,
           beforeHyphen.isLetter || beforeHyphen.isNumber {
            return leftTrimmed + rightTrimmed
        }
        if last == "—" { return leftTrimmed + rightTrimmed }
        if isNoSpaceCharacter(last) || isNoSpaceCharacter(first) { return leftTrimmed + rightTrimmed }
        if CharacterTraits.closingPunctuation.contains(first) { return leftTrimmed + rightTrimmed }
        if CharacterTraits.openingPunctuation.contains(last) { return leftTrimmed + rightTrimmed }
        return leftTrimmed + " " + rightTrimmed
    }

    private static func isNoSpaceCharacter(_ character: Character) -> Bool {
        character.unicodeScalars.first.map(CharacterTraits.isNoSpaceScript) ?? false
    }

    private static func firstWordLength(_ text: String) -> Int {
        let trimmed = text.drop { $0 == " " }
        if let first = trimmed.unicodeScalars.first, CharacterTraits.isNoSpaceScript(first) { return 1 }
        return max(1, trimmed.prefix { !$0.isWhitespace }.count)
    }
}
