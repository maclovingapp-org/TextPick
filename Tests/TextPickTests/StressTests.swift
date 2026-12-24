import CoreGraphics
import Foundation
import Testing
@testable import TextPick

@Suite("Large and odd captures", .serialized)
struct StressTests {
    @Test("A screen full of small text is assembled quickly")
    func denseScreen() {
        // 200 lines of 25 words, each its own fragment: denser than a 6K display of code.
        let fragments = (0..<200).flatMap { row in
            (0..<25).map { column in
                fragment("word\(column)", x: CGFloat(column) * 0.04, y: CGFloat(row) * 0.005, width: 0.03, height: 0.004)
            }
        }.shuffled()
        let clock = ContinuousClock()
        var document = RecognizedDocument.empty
        let elapsed = clock.measure { document = LineAssembler().assemble(fragments) }
        print("STRESS assemble \(fragments.count) fragments: \(elapsed)")
        #expect(document.lines.count == 200)
        #expect(document.lines[0].text.hasPrefix("word0 word1 word2"))
        #expect(elapsed < .seconds(10))
        _ = TextFormatter.format(document, as: .combineParagraphs)
    }

    @Test("Images of any size are prepared without failing", arguments: [(1, 1), (1, 4000), (4000, 1), (7680, 4320)])
    func imageSizes(width: Int, height: Int) throws {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try #require(context.makeImage())
        let border = try #require(ImagePreparation.borderColor(of: image)?.components)
        #expect(border[0] > 0.99 && border[1] < 0.01)
        let padded = ImagePreparation.padded(ImagePreparation.upscaledForRecognition(image))
        #expect(padded.width >= width + 48 && padded.height >= height + 48)
        let preview = ImagePreparation.thumbnail(of: image)
        #expect(max(preview.width, preview.height) <= 1600 || max(width, height) <= 1600)
    }

    @Test("Selections on every kind of display stay inside it")
    func regions() {
        let displays = [
            DisplayInfo(id: 1, frame: CGRect(x: 0, y: 0, width: 1512, height: 982), scale: 2),
            DisplayInfo(id: 2, frame: CGRect(x: -2560, y: -300, width: 2560, height: 1440), scale: 1),
            DisplayInfo(id: 3, frame: CGRect(x: 1512, y: 982, width: 1707, height: 960), scale: 1.5)
        ]
        var generator = SystemRandomNumberGenerator()
        for display in displays {
            for _ in 0..<2_000 {
                func value(_ limit: CGFloat) -> CGFloat { .random(in: -200...(limit + 200), using: &generator) }
                let selection = CaptureGeometry.rect(
                    from: CGPoint(x: value(display.frame.width), y: value(display.frame.height)),
                    to: CGPoint(x: value(display.frame.width), y: value(display.frame.height))
                )
                let region = CaptureRegion(display: display, selection: selection)
                guard region.pixelSize.width >= 1, region.pixelSize.height >= 1, region.pixelSize.width.isFinite else { continue }
                #expect(region.sourceRect.minX >= 0 && region.sourceRect.minY >= 0)
                #expect(region.sourceRect.maxX <= display.frame.width + 1 && region.sourceRect.maxY <= display.frame.height + 1)
            }
        }
    }
}
