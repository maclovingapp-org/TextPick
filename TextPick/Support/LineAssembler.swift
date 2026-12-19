import CoreGraphics
import Foundation

/// Rebuilds visual lines and reading order from Vision's text fragments.
///
/// Vision's result order is not a reliable reading order, so fragments are
/// regrouped by geometry:
/// 1. Fragments whose vertical extents overlap substantially share a line.
/// 2. Each line is ordered left-to-right, or right-to-left for RTL scripts.
/// 3. Lines are ordered top to bottom.
/// 4. Vertical gaps clearly larger than the typical line spacing mark paragraph breaks.
/// 5. Indentation is reproduced only when the capture looks like source code.
struct LineAssembler: Sendable {
    /// Minimum vertical overlap, relative to the shorter box, for two fragments to share a line.
    var sameLineOverlap: CGFloat = 0.5
    /// A horizontal gap this many characters wide separates columns; it becomes a tab.
    var columnGapInCharacters: CGFloat = 4

    func assemble(_ fragments: [TextFragment]) -> RecognizedDocument {
        let cleaned: [TextFragment] = fragments.compactMap { fragment in
            var fragment = fragment
            fragment.text = fragment.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !fragment.text.isEmpty, fragment.bounds.width > 0, fragment.bounds.height > 0 else { return nil }
            return fragment
        }
        guard !cleaned.isEmpty else { return .empty }

        let characterWidth = Statistics.median(cleaned.map { $0.bounds.width / CGFloat(max(1, $0.text.count)) }) ?? 0.01
        let groups = groupIntoLines(cleaned)
        var lines = groups.map { makeLine(from: $0, characterWidth: characterWidth) }
        lines.sort { $0.bounds.midY < $1.bounds.midY }

        markParagraphBreaks(&lines)

        let isCodeLike = Self.looksLikeCode(lines)
        if isCodeLike {
            applyIndentation(&lines, characterWidth: characterWidth)
        }
        return RecognizedDocument(lines: lines, isCodeLike: isCodeLike, characterWidth: characterWidth)
    }

    // MARK: - Grouping

    private func groupIntoLines(_ fragments: [TextFragment]) -> [[TextFragment]] {
        let sorted = fragments.sorted {
            if $0.bounds.midY != $1.bounds.midY { return $0.bounds.midY < $1.bounds.midY }
            return $0.bounds.minX < $1.bounds.minX
        }

        var groups: [[TextFragment]] = []
        for fragment in sorted {
            var bestIndex: Int?
            var bestOverlap: CGFloat = 0

            for (index, group) in groups.enumerated() {
                // Stacked fragments (overlapping horizontally) belong to different lines.
                let collides = group.contains { member in
                    Self.overlap(member.bounds.minX, member.bounds.maxX, fragment.bounds.minX, fragment.bounds.maxX)
                        > 0.3 * min(member.bounds.width, fragment.bounds.width)
                }
                if collides { continue }

                // Compare against the horizontally nearest member so gently skewed lines still group.
                guard let neighbor = group.min(by: {
                    Self.horizontalDistance($0.bounds, fragment.bounds) < Self.horizontalDistance($1.bounds, fragment.bounds)
                }) else { continue }
                let shorter = min(neighbor.bounds.height, fragment.bounds.height)
                let ratio = Self.overlap(neighbor.bounds.minY, neighbor.bounds.maxY, fragment.bounds.minY, fragment.bounds.maxY) / shorter
                if ratio >= sameLineOverlap, ratio > bestOverlap {
                    bestOverlap = ratio
                    bestIndex = index
                }
            }

            if let bestIndex {
                groups[bestIndex].append(fragment)
            } else {
                groups.append([fragment])
            }
        }
        return groups
    }

    private func makeLine(from fragments: [TextFragment], characterWidth: CGFloat) -> RecognizedLine {
        let combinedText = fragments.map(\.text).joined(separator: " ")
        let hints = fragments.compactMap(\.isRightToLeft)
        let isRightToLeft: Bool
        if hints.isEmpty {
            isRightToLeft = CharacterTraits.isPredominantlyRightToLeft(combinedText)
        } else {
            isRightToLeft = hints.filter { $0 }.count * 2 > hints.count
        }

        let ordered = isRightToLeft
            ? fragments.sorted { $0.bounds.maxX > $1.bounds.maxX }
            : fragments.sorted { $0.bounds.minX < $1.bounds.minX }

        var text = ""
        var previous: TextFragment?
        for fragment in ordered {
            if let previous {
                let gap = isRightToLeft
                    ? previous.bounds.minX - fragment.bounds.maxX
                    : fragment.bounds.minX - previous.bounds.maxX
                text += separator(between: previous.text, and: fragment.text, gap: gap, characterWidth: characterWidth)
            }
            text += fragment.text
            previous = fragment
        }

        let bounds = fragments.dropFirst().reduce(fragments[0].bounds) { $0.union($1.bounds) }
        return RecognizedLine(text: text, bounds: bounds, isRightToLeft: isRightToLeft)
    }

    private func separator(between left: String, and right: String, gap: CGFloat, characterWidth: CGFloat) -> String {
        if gap >= columnGapInCharacters * characterWidth { return "\t" }
        if let last = left.unicodeScalars.last, let first = right.unicodeScalars.first,
           CharacterTraits.isNoSpaceScript(last) && CharacterTraits.isNoSpaceScript(first) {
            return ""
        }
        return " "
    }

    // MARK: - Paragraphs and indentation

    private func markParagraphBreaks(_ lines: inout [RecognizedLine]) {
        guard lines.count > 1 else { return }
        // Vision's boxes are taller than the glyphs and often touch or overlap, so the space
        // between boxes is unreliable. Line pitch (distance between line centers) is stable:
        // a blank line roughly doubles it.
        let typicalHeight = Statistics.median(lines.map(\.bounds.height)) ?? 0
        let pitches = zip(lines, lines.dropFirst()).map { $1.bounds.midY - $0.bounds.midY }
        // Ordinary line spacing is the tightest spacing in a block, so the smallest plausible
        // pitch is the baseline (a median would be skewed when there are few lines).
        let threshold: CGFloat
        if pitches.count >= 2, let basePitch = pitches.filter({ $0 >= 0.6 * typicalHeight }).min() {
            threshold = max(1.6 * basePitch, 1.2 * typicalHeight)
        } else {
            threshold = 1.75 * typicalHeight
        }

        for index in 1..<lines.count where pitches[index - 1] > threshold {
            lines[index].startsParagraph = true
        }
    }

    private func applyIndentation(_ lines: inout [RecognizedLine], characterWidth: CGFloat) {
        guard characterWidth > 0, let margin = lines.map(\.bounds.minX).min() else { return }
        for index in lines.indices {
            let columns = ((lines[index].bounds.minX - margin) / characterWidth).rounded()
            lines[index].indentation = min(48, max(0, Int(columns)))
        }
    }

    static func looksLikeCode(_ lines: [RecognizedLine]) -> Bool {
        guard lines.count >= 2 else {
            return lines.first.map { CharacterTraits.codeScore($0.text) >= 3 } ?? false
        }
        let scores = lines.map { CharacterTraits.codeScore($0.text) }
        let signalling = scores.filter { $0 >= 1 }.count
        return scores.contains { $0 >= 2 } && Double(signalling) / Double(lines.count) >= 0.4
    }

    // MARK: - Geometry helpers

    private static func overlap(_ aMin: CGFloat, _ aMax: CGFloat, _ bMin: CGFloat, _ bMax: CGFloat) -> CGFloat {
        max(0, min(aMax, bMax) - max(aMin, bMin))
    }

    private static func horizontalDistance(_ a: CGRect, _ b: CGRect) -> CGFloat {
        if a.maxX < b.minX { return b.minX - a.maxX }
        if b.maxX < a.minX { return a.minX - b.maxX }
        return 0
    }
}

enum Statistics {
    static func median(_ values: [CGFloat]) -> CGFloat? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }
}
