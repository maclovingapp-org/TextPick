import CoreGraphics
import CoreText
import Foundation
import Vision

/// On-device text recognition with Vision.
struct TextRecognitionService: Sendable {
    struct Options: Equatable, Sendable {
        var detectsLanguageAutomatically = true
        /// Preferred languages in priority order. Empty means "let Vision decide".
        var languages: [Locale.Language] = []
    }

    /// Recognizes text in `image` off the main actor.
    ///
    /// Returned bounds are normalized with a top-left origin.
    @concurrent
    func recognize(_ image: CGImage, options: Options) async throws -> [TextFragment] {
        let prepared = ImagePreparation.padded(ImagePreparation.upscaledForRecognition(image))

        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = options.detectsLanguageAutomatically || options.languages.isEmpty
        if !options.languages.isEmpty {
            let supported = Set(request.supportedRecognitionLanguages.map(\.minimalIdentifier))
            let usable = options.languages.filter { supported.contains($0.minimalIdentifier) }
            if !usable.isEmpty { request.recognitionLanguages = usable }
        }
        // Let small text in tall captures through: roughly 8 px minimum glyph height.
        let height = CGFloat(prepared.height)
        request.minimumTextHeightFraction = Float(min(1.0 / 32.0, max(0.0, 8.0 / max(height, 1))))

        let observations: [RecognizedTextObservation]
        do {
            observations = try await request.perform(on: prepared)
        } catch {
            Log.recognition.error("Vision request failed: \((error as NSError).code)")
            throw CaptureError.recognitionFailed(error.localizedDescription)
        }
        try Task.checkCancellation()

        return observations.compactMap { observation in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            let box = observation.boundingBox
            // Vision uses a bottom-left origin; flip to top-left.
            let bounds = CGRect(
                x: box.origin.x,
                y: 1 - box.origin.y - box.height,
                width: box.width,
                height: box.height
            )
            let direction: Bool? = switch observation.textDirection {
            case .rightToLeft: true
            case .leftToRight: false
            default: nil
            }
            return TextFragment(text: candidate.string, bounds: bounds, confidence: candidate.confidence, isRightToLeft: direction)
        }
    }

    /// Loads Vision's text-recognition models ahead of the first capture.
    ///
    /// The first request after an app is installed or updated compiles the models, which
    /// can take many seconds; later requests take a fraction of a second. Recognizing a
    /// tiny rendered sample in the background moves that one-time cost off the capture path.
    @concurrent
    func prewarm() async {
        guard let sample = ImagePreparation.warmUpSample() else { return }
        _ = try? await recognize(sample, options: Options())
    }

    /// Languages Vision can recognize on this Mac, in Vision's order.
    static func supportedLanguages() -> [Locale.Language] {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        return request.supportedRecognitionLanguages
    }
}

/// Image helpers that keep everything in memory.
enum ImagePreparation {
    /// Standard-resolution captures of small text recognize better at 2×.
    static func upscaledForRecognition(_ image: CGImage) -> CGImage {
        let longest = max(image.width, image.height)
        guard image.height < 200 || longest < 600, longest <= 4000 else { return image }
        return resized(image, scale: 2) ?? image
    }

    /// Surrounds the image with a margin in its own border color. Vision reads text that
    /// touches the image edge poorly, and tight selections often clip right up to the glyphs.
    /// Only relative geometry is used afterwards, so the margin does not affect layout.
    static func padded(_ image: CGImage, by padding: Int = 24) -> CGImage {
        let width = image.width + padding * 2
        let height = image.height + padding * 2
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
              ) else { return image }
        context.setFillColor(borderColor(of: image) ?? CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.draw(image, in: CGRect(x: padding, y: padding, width: image.width, height: image.height))
        return context.makeImage() ?? image
    }

    /// The most common of the four corner colors, a good estimate of the background.
    static func borderColor(of image: CGImage) -> CGColor? {
        let corners = [(0, 0), (image.width - 1, 0), (0, image.height - 1), (image.width - 1, image.height - 1)]
        let samples = corners.compactMap { x, y -> [UInt8]? in
            guard let pixel = image.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)) else { return nil }
            var rgba = [UInt8](repeating: 0, count: 4)
            // The context writes to this memory until it's done drawing, so it has to stay valid.
            let isDrawn = rgba.withUnsafeMutableBytes { bytes in
                guard let context = CGContext(
                    data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) else { return false }
                context.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                return true
            }
            return isDrawn ? rgba : nil
        }
        guard !samples.isEmpty else { return nil }
        let best = samples.max { a, b in
            samples.filter { $0 == a }.count < samples.filter { $0 == b }.count
        }!
        return CGColor(srgbRed: CGFloat(best[0]) / 255, green: CGFloat(best[1]) / 255, blue: CGFloat(best[2]) / 255, alpha: 1)
    }

    /// A small dark-on-light "Aa" used to warm up recognition.
    static func warmUpSample() -> CGImage? {
        guard let context = CGContext(
            data: nil, width: 160, height: 64, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 160, height: 64))
        let font = CTFontCreateUIFontForLanguage(.system, 36, nil)
        let text = CFAttributedStringCreate(nil, "Aa 12" as CFString, [kCTFontAttributeName: font as Any] as CFDictionary)!
        context.textPosition = CGPoint(x: 12, y: 18)
        CTLineDraw(CTLineCreateWithAttributedString(text), context)
        return context.makeImage()
    }

    /// A downscaled copy for the review preview, so the full capture can be released.
    static func thumbnail(of image: CGImage, maxPixelDimension: CGFloat = 1600) -> CGImage {
        let longest = CGFloat(max(image.width, image.height))
        guard longest > maxPixelDimension else { return image }
        return resized(image, scale: maxPixelDimension / longest) ?? image
    }

    private static func resized(_ image: CGImage, scale: CGFloat) -> CGImage? {
        let width = max(1, Int((CGFloat(image.width) * scale).rounded()))
        let height = max(1, Int((CGFloat(image.height) * scale).rounded()))
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
              ) else { return nil }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }
}
