import CoreGraphics
import Testing
@testable import TextPick

@Suite("Display and pixel coordinate conversion")
struct CaptureGeometryTests {
    @Test("A drag in any direction produces the same rectangle")
    func dragDirections() {
        let expected = CGRect(x: 10, y: 20, width: 90, height: 60)
        let corners = [CGPoint(x: 10, y: 20), CGPoint(x: 100, y: 80)]
        #expect(CaptureGeometry.rect(from: corners[0], to: corners[1]) == expected)
        #expect(CaptureGeometry.rect(from: corners[1], to: corners[0]) == expected)
        #expect(CaptureGeometry.rect(from: CGPoint(x: 10, y: 80), to: CGPoint(x: 100, y: 20)) == expected)
        #expect(CaptureGeometry.rect(from: CGPoint(x: 100, y: 20), to: CGPoint(x: 10, y: 80)) == expected)
    }

    @Test("Tiny drags are treated as clicks")
    func meaningfulSelection() {
        #expect(!CaptureGeometry.isMeaningfulSelection(CGRect(x: 0, y: 0, width: 3, height: 200)))
        #expect(!CaptureGeometry.isMeaningfulSelection(.zero))
        #expect(CaptureGeometry.isMeaningfulSelection(CGRect(x: 0, y: 0, width: 4, height: 4)))
    }

    @Test("Bottom-left AppKit rects flip to top-left capture rects")
    func flipping() {
        let flipped = CaptureGeometry.flipped(CGRect(x: 10, y: 20, width: 100, height: 50), displayHeight: 1080)
        #expect(flipped == CGRect(x: 10, y: 1010, width: 100, height: 50))
    }

    @Test("At 1×, fractional points expand outward to whole pixels")
    func pixelAlignmentAt1x() {
        let aligned = CaptureGeometry.pixelAligned(CGRect(x: 10.3, y: 20.6, width: 100.2, height: 50.1), scale: 1)
        #expect(aligned == CGRect(x: 10, y: 20, width: 101, height: 51))
    }

    @Test("At 2×, half points land on exact pixels and the rest expand outward")
    func pixelAlignmentAt2x() {
        let aligned = CaptureGeometry.pixelAligned(CGRect(x: 10.25, y: 20.5, width: 100, height: 50), scale: 2)
        #expect(aligned == CGRect(x: 20, y: 41, width: 201, height: 100))
    }

    @Test("A Retina region maps points to a 2× pixel image")
    func retinaRegion() {
        let display = DisplayInfo(id: 1, frame: CGRect(x: 0, y: 0, width: 1512, height: 982), scale: 2)
        let region = CaptureRegion(display: display, selection: CGRect(x: 100, y: 200, width: 300, height: 150))
        #expect(region.sourceRect == CGRect(x: 100, y: 632, width: 300, height: 150))
        #expect(region.pixelSize == CGSize(width: 600, height: 300))
    }

    @Test("A full-display selection covers every pixel exactly")
    func fullDisplay() {
        let display = DisplayInfo(id: 1, frame: CGRect(x: 0, y: 0, width: 1512, height: 982), scale: 2)
        let region = CaptureRegion(display: display, selection: CGRect(origin: .zero, size: display.frame.size))
        #expect(region.pixelSize == CGSize(width: 3024, height: 1964))
        #expect(region.sourceRect == CGRect(x: 0, y: 0, width: 1512, height: 982))
    }

    @Test("A standard display with a negative origin converts in display-local space")
    func negativeOriginRegion() {
        let display = DisplayInfo(id: 2, frame: CGRect(x: -1920, y: -200, width: 1920, height: 1080), scale: 1)
        let region = CaptureRegion(display: display, selection: CGRect(x: 50.5, y: 100.25, width: 200, height: 100))
        #expect(region.sourceRect == CGRect(x: 50, y: 879, width: 201, height: 101))
        #expect(region.pixelSize == CGSize(width: 201, height: 101))
        #expect(region.globalQuartzRect(primaryDisplayHeight: 1080) == CGRect(x: -1869.5, y: 1079.75, width: 200, height: 100))
    }

    @Test("Selections are clamped to the display where they began")
    func clampingToDisplay() {
        let display = DisplayInfo(id: 1, frame: CGRect(x: 0, y: 0, width: 800, height: 600), scale: 2)
        let region = CaptureRegion(display: display, selection: CGRect(x: -50, y: 500, width: 200, height: 300))
        #expect(region.selection == CGRect(x: 0, y: 500, width: 150, height: 100))
        #expect(region.pixelSize == CGSize(width: 300, height: 200))
        #expect(region.sourceRect == CGRect(x: 0, y: 0, width: 150, height: 100))

        let point = CaptureGeometry.clamp(CGPoint(x: 900, y: -20), to: CGRect(x: 0, y: 0, width: 800, height: 600))
        #expect(point == CGPoint(x: 800, y: 0))
    }

    @Test("Global points convert to local points on displays with non-zero and negative origins")
    func globalToLocal() {
        let left = CGRect(x: -1920, y: 0, width: 1920, height: 1080)
        #expect(CaptureGeometry.localPoint(CGPoint(x: -1000, y: 500), in: left) == CGPoint(x: 920, y: 500))

        let above = CGRect(x: 0, y: 1080, width: 2560, height: 1440)
        #expect(CaptureGeometry.localPoint(CGPoint(x: 100, y: 2000), in: above) == CGPoint(x: 100, y: 920))
        #expect(CaptureGeometry.globalPoint(CGPoint(x: 100, y: 920), in: above) == CGPoint(x: 100, y: 2000))
    }

    @Test("The pointer is matched to the right display, including shared edges")
    func displayLookup() {
        let primary = DisplayInfo(id: 1, frame: CGRect(x: 0, y: 0, width: 1920, height: 1080), scale: 1)
        let left = DisplayInfo(id: 2, frame: CGRect(x: -2560, y: -180, width: 2560, height: 1440), scale: 2)
        let top = DisplayInfo(id: 3, frame: CGRect(x: 0, y: 1080, width: 1512, height: 982), scale: 2)
        let displays = [primary, left, top]

        #expect(CaptureGeometry.display(containing: CGPoint(x: -10, y: 0), in: displays)?.id == 2)
        #expect(CaptureGeometry.display(containing: CGPoint(x: 1919.5, y: 1079.5), in: displays)?.id == 1)
        #expect(CaptureGeometry.display(containing: CGPoint(x: 100, y: 1080), in: displays)?.id == 3)
        #expect(CaptureGeometry.display(containing: CGPoint(x: 5000, y: 5000), in: displays) == nil)
    }
}
