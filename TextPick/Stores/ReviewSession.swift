import CoreGraphics
import Foundation
import Observation

/// A reduced copy of the captured pixels, kept in memory only for verification.
struct CapturePreview: Equatable, Sendable {
    var image: CGImage
    /// Size of the original capture in device pixels.
    var pixelSize: CGSize

    static func == (lhs: CapturePreview, rhs: CapturePreview) -> Bool {
        lhs.image === rhs.image && lhs.pixelSize == rhs.pixelSize
    }
}

/// State for the result currently under review. Only one exists at a time.
@MainActor
@Observable
final class ReviewSession {
    private(set) var draft: ReviewDraft
    let preview: CapturePreview?
    let capturedAt: Date

    init(document: RecognizedDocument, mode: OutputMode, preview: CapturePreview?, capturedAt: Date = .now) {
        draft = ReviewDraft(document: document, mode: mode)
        self.preview = preview
        self.capturedAt = capturedAt
    }

    var mode: OutputMode {
        get { draft.mode }
        set { draft.switchMode(to: newValue) }
    }

    /// The live editor contents. Copy always reads this value.
    var text: String {
        get { draft.text }
        set { draft.text = newValue }
    }

    var isEdited: Bool { draft.isEdited }

    var statistics: TextStatistics { TextStatistics(draft.text) }

    func revertEdits() {
        draft.revertEdits()
    }
}
