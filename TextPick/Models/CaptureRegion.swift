import CoreGraphics
import Foundation

/// A connected display, described in AppKit's global coordinate space.
struct DisplayInfo: Equatable, Sendable {
    var id: CGDirectDisplayID
    /// Frame in AppKit global coordinates (origin at the bottom-left of the primary display, y up).
    var frame: CGRect
    /// Backing scale factor (1 for standard displays, 2 for Retina).
    var scale: CGFloat
}

/// Exactly what to capture: a rectangle on one display, aligned to whole device pixels.
struct CaptureRegion: Equatable, Sendable {
    var display: DisplayInfo
    /// The selection as drawn, in display-local AppKit points (bottom-left origin).
    var selection: CGRect
    /// The rectangle ScreenCaptureKit should read, in display-local points with a top-left origin.
    /// Expanded outward so its edges fall on device pixel boundaries.
    var sourceRect: CGRect
    /// Size of the resulting image in device pixels.
    var pixelSize: CGSize

    init(display: DisplayInfo, selection: CGRect) {
        let clamped = CaptureGeometry.clamp(selection, to: CGRect(origin: .zero, size: display.frame.size))
        let flipped = CaptureGeometry.flipped(clamped, displayHeight: display.frame.height)
        let pixels = CaptureGeometry.pixelAligned(flipped, scale: display.scale)
        let displayPixelBounds = CGRect(
            x: 0, y: 0,
            width: (display.frame.width * display.scale).rounded(),
            height: (display.frame.height * display.scale).rounded()
        )
        let bounded = pixels.intersection(displayPixelBounds)

        self.display = display
        self.selection = clamped
        self.pixelSize = bounded.size
        self.sourceRect = CGRect(
            x: bounded.minX / display.scale,
            y: bounded.minY / display.scale,
            width: bounded.width / display.scale,
            height: bounded.height / display.scale
        )
    }

    /// The same rectangle expressed in CoreGraphics global display coordinates
    /// (origin at the top-left of the primary display, y down).
    func globalQuartzRect(primaryDisplayHeight: CGFloat) -> CGRect {
        let global = selection.offsetBy(dx: display.frame.minX, dy: display.frame.minY)
        return CaptureGeometry.quartzRect(fromAppKit: global, primaryDisplayHeight: primaryDisplayHeight)
    }
}
