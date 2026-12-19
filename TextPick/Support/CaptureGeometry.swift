import CoreGraphics

/// Pure coordinate math shared by the selection overlay and the capture service.
///
/// Three spaces are involved:
/// - **AppKit global**: origin at the bottom-left of the primary display, y up.
///   Secondary displays can have negative origins.
/// - **Display-local AppKit**: the same orientation, relative to one display's origin.
///   Overlay windows cover a display exactly, so view coordinates are in this space.
/// - **Display-local top-left**: what ScreenCaptureKit's `sourceRect` expects.
enum CaptureGeometry {
    /// Selections smaller than this (in points) on either axis are treated as a click.
    static let minimumSelectionSide: CGFloat = 4

    /// The rectangle spanned by two drag points, whichever direction the drag went.
    static func rect(from start: CGPoint, to end: CGPoint) -> CGRect {
        CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )
    }

    static func isMeaningfulSelection(_ rect: CGRect) -> Bool {
        rect.width >= minimumSelectionSide && rect.height >= minimumSelectionSide
    }

    /// Converts an AppKit global point into a display's local space.
    static func localPoint(_ global: CGPoint, in displayFrame: CGRect) -> CGPoint {
        CGPoint(x: global.x - displayFrame.minX, y: global.y - displayFrame.minY)
    }

    /// Converts a display-local point back into AppKit global space.
    static func globalPoint(_ local: CGPoint, in displayFrame: CGRect) -> CGPoint {
        CGPoint(x: local.x + displayFrame.minX, y: local.y + displayFrame.minY)
    }

    /// The display whose frame contains `point` (AppKit global). Edges belong to the display
    /// on their lower/left side, matching how AppKit reports the pointer on shared edges.
    static func display(containing point: CGPoint, in displays: [DisplayInfo]) -> DisplayInfo? {
        displays.first { display in
            let frame = display.frame
            return point.x >= frame.minX && point.x < frame.maxX && point.y >= frame.minY && point.y < frame.maxY
        } ?? displays.first { $0.frame.contains(point) }
    }

    static func clamp(_ point: CGPoint, to bounds: CGRect) -> CGPoint {
        CGPoint(
            x: min(max(point.x, bounds.minX), bounds.maxX),
            y: min(max(point.y, bounds.minY), bounds.maxY)
        )
    }

    static func clamp(_ rect: CGRect, to bounds: CGRect) -> CGRect {
        let intersection = rect.standardized.intersection(bounds)
        return intersection.isNull ? .zero : intersection
    }

    /// Flips a display-local AppKit rect (bottom-left origin) to a top-left origin.
    static func flipped(_ rect: CGRect, displayHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: displayHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    /// Scales a point rect to device pixels and expands it outward to whole pixels,
    /// so the captured image always contains everything inside the drawn selection.
    static func pixelAligned(_ rect: CGRect, scale: CGFloat) -> CGRect {
        let scaled = CGRect(x: rect.minX * scale, y: rect.minY * scale, width: rect.width * scale, height: rect.height * scale)
        // Snap values that are within floating-point noise of a pixel boundary before rounding outward.
        func snap(_ value: CGFloat) -> CGFloat {
            let rounded = value.rounded()
            return abs(value - rounded) < 0.001 ? rounded : value
        }
        let minX = snap(scaled.minX).rounded(.down)
        let minY = snap(scaled.minY).rounded(.down)
        let maxX = snap(scaled.maxX).rounded(.up)
        let maxY = snap(scaled.maxY).rounded(.up)
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// Converts an AppKit global rect into CoreGraphics global display space
    /// (origin at the top-left of the primary display, y down).
    static func quartzRect(fromAppKit rect: CGRect, primaryDisplayHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryDisplayHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}
