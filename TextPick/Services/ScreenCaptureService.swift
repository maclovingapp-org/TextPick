import CoreGraphics
import Foundation
import ScreenCaptureKit

/// Captures exactly one region of one display with ScreenCaptureKit.
///
/// The app's own windows (including the selection overlay) are excluded
/// from the capture, so the scrim never contaminates the image.
struct ScreenCaptureService: Sendable {
    func capture(_ region: CaptureRegion) async throws -> CGImage {
        guard region.pixelSize.width >= 1, region.pixelSize.height >= 1 else {
            throw CaptureError.captureFailed("The selected area is empty.")
        }

        let content: SCShareableContent
        do {
            content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        } catch {
            throw Self.map(error)
        }

        guard let display = content.displays.first(where: { $0.displayID == region.display.id }) else {
            throw CaptureError.displayConfigurationChanged
        }

        let processID = ProcessInfo.processInfo.processIdentifier
        let ownApplications = content.applications.filter { $0.processID == processID }
        let filter: SCContentFilter
        if ownApplications.isEmpty {
            let ownWindows = content.windows.filter { $0.owningApplication?.processID == processID }
            filter = SCContentFilter(display: display, excludingWindows: ownWindows)
        } else {
            filter = SCContentFilter(display: display, excludingApplications: ownApplications, exceptingWindows: [])
        }

        // ScreenCaptureKit reports the true point-to-pixel scale for the display mode.
        let pixelScale = CGFloat(filter.pointPixelScale)
        let scale = pixelScale > 0 ? pixelScale : region.display.scale

        let configuration = SCStreamConfiguration()
        configuration.sourceRect = region.sourceRect
        configuration.width = max(1, Int((region.sourceRect.width * scale).rounded()))
        configuration.height = max(1, Int((region.sourceRect.height * scale).rounded()))
        configuration.scalesToFit = false
        configuration.showsCursor = false
        configuration.captureResolution = .best
        configuration.colorSpaceName = CGColorSpace.sRGB
        configuration.pixelFormat = kCVPixelFormatType_32BGRA

        do {
            let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
            Log.capture.debug("Captured \(image.width)×\(image.height) px")
            return image
        } catch {
            throw Self.map(error)
        }
    }

    private static func map(_ error: any Error) -> CaptureError {
        if let error = error as? CaptureError { return error }
        let nsError = error as NSError
        if nsError.domain == SCStreamErrorDomain, nsError.code == SCStreamError.Code.userDeclined.rawValue {
            return .permissionDenied
        }
        Log.capture.error("Capture failed: \(nsError.domain, privacy: .public) \(nsError.code)")
        if !CGPreflightScreenCaptureAccess() {
            return .permissionDenied
        }
        return .captureFailed(nsError.localizedDescription)
    }
}
