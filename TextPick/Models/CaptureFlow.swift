import Foundation

/// The stage of the capture pipeline that is currently running.
enum CapturePhase: Equatable, Sendable {
    case idle
    case selecting
    case capturing
    case recognizing
}

enum CaptureEvent: Equatable, Sendable {
    case selectionFinished
    case selectionCancelled
    case imageCaptured
    case recognitionFinished
    case failed
    case cancelled
}

/// A small state machine that serializes capture sessions.
///
/// Each session receives a generation number. Events from a superseded
/// session are rejected, so a slow recognition pass can never overwrite the
/// result of a newer capture.
struct CaptureFlow: Equatable, Sendable {
    private(set) var phase: CapturePhase = .idle
    private(set) var generation = 0

    var isBusy: Bool { phase != .idle }

    /// A selection overlay is already on screen; starting another would stack overlays.
    var canBegin: Bool { phase != .selecting }

    /// Starts a new session, superseding any capture or recognition that is still running.
    /// Returns `nil` when a selection is already in progress.
    mutating func begin() -> Int? {
        guard canBegin else { return nil }
        generation += 1
        phase = .selecting
        return generation
    }

    /// Applies an event from the session identified by `generation`.
    /// Returns `false` when the event is stale or not valid in the current phase.
    @discardableResult
    mutating func apply(_ event: CaptureEvent, generation: Int) -> Bool {
        guard generation == self.generation else { return false }
        switch (phase, event) {
        case (.selecting, .selectionFinished):
            phase = .capturing
        case (.selecting, .selectionCancelled):
            phase = .idle
        case (.capturing, .imageCaptured):
            phase = .recognizing
        case (.recognizing, .recognitionFinished):
            phase = .idle
        case (.selecting, .failed), (.capturing, .failed), (.recognizing, .failed),
             (.selecting, .cancelled), (.capturing, .cancelled), (.recognizing, .cancelled):
            phase = .idle
        default:
            return false
        }
        return true
    }

    func isCurrent(_ generation: Int) -> Bool {
        generation == self.generation && phase != .idle
    }
}
