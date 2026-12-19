import Foundation

/// Failures the capture pipeline can report to the person using the app.
enum CaptureError: Error, Equatable, Sendable {
    case permissionDenied
    case displayConfigurationChanged
    case captureFailed(String)
    case recognitionFailed(String)

    var title: String {
        switch self {
        case .permissionDenied: "Screen Recording Is Off"
        case .displayConfigurationChanged: "Displays Changed"
        case .captureFailed: "Couldn’t Capture the Screen"
        case .recognitionFailed: "Couldn’t Read the Text"
        }
    }

    var message: String {
        switch self {
        case .permissionDenied:
            "Turn on TextPick in System Settings › Privacy & Security › Screen & System Audio Recording. If macOS asks, choose Quit & Reopen."
        case .displayConfigurationChanged:
            "A display was connected, disconnected, or rearranged during the capture. Try again."
        case .captureFailed(let detail):
            "macOS couldn’t provide an image of the selected area. \(detail)"
        case .recognitionFailed(let detail):
            "Text recognition didn’t finish. \(detail)"
        }
    }

    var symbolName: String {
        switch self {
        case .permissionDenied: "lock.rectangle"
        case .displayConfigurationChanged: "display.2"
        case .captureFailed: "exclamationmark.triangle"
        case .recognitionFailed: "text.badge.xmark"
        }
    }
}
