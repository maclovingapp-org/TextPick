import Foundation

/// Script and punctuation facts used when joining recognized text.
enum CharacterTraits {
    /// Scripts written without spaces between words, where joining wrapped
    /// lines must not introduce a space. Hangul is intentionally excluded:
    /// Korean separates words with spaces.
    static func isNoSpaceScript(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x2E80...0x2FDF,   // CJK radicals, Kangxi radicals
             0x3000...0x303F,   // CJK symbols and punctuation
             0x3040...0x309F,   // Hiragana
             0x30A0...0x30FF,   // Katakana
             0x3100...0x312F,   // Bopomofo
             0x31F0...0x31FF,   // Katakana phonetic extensions
             0x3400...0x4DBF,   // CJK extension A
             0x4E00...0x9FFF,   // CJK unified ideographs
             0xF900...0xFAFF,   // CJK compatibility ideographs
             0xFF00...0xFF60,   // Fullwidth forms (punctuation and letters)
             0xFF61...0xFF9F,   // Halfwidth Katakana and punctuation
             0x20000...0x3134F, // CJK extensions B–G
             0x0E00...0x0E7F,   // Thai
             0x0E80...0x0EFF,   // Lao
             0x0F00...0x0FFF,   // Tibetan
             0x1000...0x109F,   // Myanmar
             0x1780...0x17FF:   // Khmer
            return true
        default:
            return false
        }
    }

    static func isRightToLeftScalar(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x0590...0x05FF,   // Hebrew
             0x0600...0x06FF,   // Arabic
             0x0700...0x074F,   // Syriac
             0x0750...0x077F,   // Arabic supplement
             0x0780...0x07BF,   // Thaana
             0x07C0...0x07FF,   // N'Ko
             0x0800...0x08FF,   // Samaritan, Mandaic, Arabic extended
             0xFB1D...0xFDFF,   // Hebrew and Arabic presentation forms A
             0xFE70...0xFEFF:   // Arabic presentation forms B
            return true
        default:
            return false
        }
    }

    /// True when strong right-to-left letters outnumber strong left-to-right letters.
    static func isPredominantlyRightToLeft(_ text: String) -> Bool {
        var rtl = 0
        var ltr = 0
        for scalar in text.unicodeScalars where scalar.properties.isAlphabetic {
            if isRightToLeftScalar(scalar) {
                rtl += 1
            } else {
                ltr += 1
            }
        }
        return rtl > ltr
    }

    /// Characters that attach to the preceding word, so no space goes before them.
    static let closingPunctuation: Set<Character> = [
        ",", ".", ";", ":", "!", "?", ")", "]", "}", "%", "…", "’", "”", "»", "›",
        "、", "。", "，", "．", "：", "；", "！", "？", "）", "」", "』", "】", "〉", "》",
        "،", "؛", "؟", "٪"
    ]

    /// Characters that attach to the following word, so no space goes after them.
    static let openingPunctuation: Set<Character> = [
        "(", "[", "{", "“", "‘", "«", "‹", "¿", "¡", "（", "「", "『", "【", "〈", "《", "/"
    ]

    static let hyphens: Set<Character> = ["-", "\u{2010}", "\u{00AD}"]

    static let bulletMarkers: Set<Character> = [
        "•", "◦", "▪", "▫", "‣", "∙", "·", "●", "○", "■", "□", "◆", "◇", "▶", "►", "–", "—", "-", "*", "+", "✓", "✔", "☐", "☑", "☒"
    ]

    /// Whether a line starts like a list item: a bullet, or a short number or letter followed by `.` or `)`.
    static func isListItem(_ line: String) -> Bool {
        let trimmed = line.drop { $0 == " " || $0 == "\t" }
        guard let first = trimmed.first else { return false }

        if bulletMarkers.contains(first) {
            let rest = trimmed.dropFirst()
            return rest.first.map { $0 == " " || $0 == "\t" } ?? false
        }

        var body = trimmed[...]
        if body.first == "(" { body = body.dropFirst() }

        let digits = body.prefix { $0.isASCII && $0.isNumber }
        if (1...3).contains(digits.count) {
            let afterDigits = body.dropFirst(digits.count)
            return hasMarkerTerminator(afterDigits)
        }

        // Single-letter markers such as "a)" or "b." (uppercase only with ")" to avoid initials like "J. Smith").
        if let letter = body.first, letter.isLetter, letter.isASCII {
            let afterLetter = body.dropFirst()
            guard let terminator = afterLetter.first else { return false }
            if terminator == ")" || (terminator == "." && letter.isLowercase) {
                return hasMarkerTerminator(afterLetter)
            }
        }
        return false
    }

    private static func hasMarkerTerminator(_ text: Substring) -> Bool {
        guard let terminator = text.first, terminator == "." || terminator == ")" else { return false }
        let rest = text.dropFirst()
        return rest.first.map { $0 == " " || $0 == "\t" } ?? false
    }

    /// Rough signal that a line is source code rather than prose.
    static func codeScore(_ line: String) -> Int {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return 0 }
        var score = 0
        if let last = trimmed.last, "{};".contains(last) { score += 2 }
        if trimmed == "}" || trimmed == "{" || trimmed == ")" { score += 2 }
        let codeTokens = ["==", "!=", "=>", "->", "::", "&&", "||", "();", "){", ") {", "</", "/>", "+=", "-="]
        if codeTokens.contains(where: trimmed.contains) { score += 1 }
        let keywords = [
            "func ", "let ", "var ", "const ", "def ", "class ", "struct ", "enum ", "import ", "return ",
            "if (", "for (", "while (", "#include", "#import", "public ", "private ", "static ", "fn ", "#!/", "//", "/*"
        ]
        if keywords.contains(where: trimmed.hasPrefix) { score += 1 }
        return score
    }
}
