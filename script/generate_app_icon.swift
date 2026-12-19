#!/usr/bin/env swift
// Renders the app icon PNGs into the asset catalog: a page of text being scanned inside four capture corners.
// Usage: swift script/generate_app_icon.swift <path to AppIcon.appiconset>

import AppKit
import CoreGraphics

let outputDirectory = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "TextPick/Resources/Assets.xcassets/AppIcon.appiconset")
let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

// MARK: - Shapes (1680-point artboard, y down; the icon body spans 40 to 1640)

let artboardCenter: CGFloat = 840

let body: CGPath = {
    let path = CGMutablePath()
    let near: CGFloat = 40, far: CGFloat = 1640, start: CGFloat = 420, control: CGFloat = 201
    let farStart = 1680 - start, farControl = 1680 - control
    path.move(to: point(start, near))
    path.addLine(to: point(farStart, near))
    path.addCurve(to: point(far, start), control1: point(farControl, near), control2: point(far, control))
    path.addLine(to: point(far, farStart))
    path.addCurve(to: point(farStart, far), control1: point(far, farControl), control2: point(farControl, far))
    path.addLine(to: point(start, far))
    path.addCurve(to: point(near, farStart), control1: point(control, far), control2: point(near, farControl))
    path.addLine(to: point(near, start))
    path.addCurve(to: point(start, near), control1: point(near, control), control2: point(control, near))
    path.closeSubpath()
    return path
}()

let page = CGPath(roundedRect: CGRect(x: 104, y: 104, width: 1472, height: 1472), cornerWidth: 290, cornerHeight: 290, transform: nil)

/// The top-left capture corner's front face.
let cornerFace: CGPath = {
    let path = CGMutablePath()
    path.move(to: point(556, 110))
    path.addLine(to: point(440, 110))
    path.addCurve(to: point(110, 440), control1: point(232, 110), control2: point(110, 232))
    path.addLine(to: point(110, 556))
    return path.copy(strokingWithWidth: 140, lineCap: .round, lineJoin: .round, miterLimit: 2).normalized()
}()

func scaledToCenter(_ path: CGPath, _ scale: CGFloat) -> CGPath {
    var transform = CGAffineTransform(translationX: artboardCenter, y: artboardCenter)
        .scaledBy(x: scale, y: scale).translatedBy(x: -artboardCenter, y: -artboardCenter)
    return path.copy(using: &transform)!
}

/// The corner's side: the face swept toward the middle of the icon, as if extruded into the page.
let cornerSide: CGPath = stride(from: 0.917, through: 1.0, by: 0.0083).reduce(scaledToCenter(cornerFace, 0.917)) {
    $0.union(scaledToCenter(cornerFace, $1))
}

func mirrored(_ path: CGPath, x: Bool, y: Bool) -> CGPath {
    var transform = CGAffineTransform(a: x ? -1 : 1, b: 0, c: 0, d: y ? -1 : 1, tx: x ? 1680 : 0, ty: y ? 1680 : 0)
    return path.copy(using: &transform)!
}

/// Text on the page: the top of each row and the ends of its bars.
let textRows: [(top: CGFloat, bars: [(CGFloat, CGFloat)])] = [
    (388, [(452, 920), (983, 1228)]),
    (600, [(452, 760), (823, 1228)]),
    (812, [(452, 636), (700, 1228)]),
    (1024, [(452, 860), (923, 1228)]),
    (1237, [(452, 696), (760, 1228)])
]

// MARK: - Painting

func gradient(_ stops: [(CGFloat, CGColor)]) -> CGGradient {
    CGGradient(colorsSpace: sRGB, colors: stops.map(\.1) as CFArray, locations: stops.map(\.0))!
}

/// Fills a shape with a top-to-bottom gradient whose stops are artboard heights.
func fillVertical(_ context: CGContext, _ shape: CGPath, _ stops: [(CGFloat, CGColor)]) {
    let top = stops.first!.0, bottom = stops.last!.0
    context.saveGState()
    context.addPath(shape)
    context.clip()
    context.drawLinearGradient(
        gradient(stops.map { (($0.0 - top) / (bottom - top), $0.1) }),
        start: point(0, top), end: point(0, bottom), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    context.restoreGState()
}

func fillBar(_ context: CGContext, _ rect: CGRect) {
    context.addPath(CGPath(roundedRect: rect, cornerWidth: rect.height / 2, cornerHeight: rect.height / 2, transform: nil))
    context.fillPath()
}

/// Draws the icon in a macOS icon grid (824-point body, 100-point margin on a 1024-point canvas).
func drawIcon(in context: CGContext, size: CGFloat) {
    let unit = size / 1024 * 824 / 1600 // One artboard point in pixels. Shadows ignore the transform, so they use it by hand.
    context.translateBy(x: size * 100 / 1024, y: size * 924 / 1024)
    context.scaleBy(x: unit, y: -unit)
    context.translateBy(x: -40, y: -40)

    func shadow(down: CGFloat, blur: CGFloat, _ shade: CGColor) {
        context.setShadow(offset: CGSize(width: 0, height: -down * unit), blur: blur * unit, color: shade)
    }
    /// Draws only a shape's blurred glow: the shape itself sits far outside the canvas.
    func glow(_ shape: CGPath, down: CGFloat = 0, blur: CGFloat, _ shade: CGColor) {
        let away: CGFloat = 4000
        var transform = CGAffineTransform(translationX: -away, y: 0)
        context.saveGState()
        context.setShadow(offset: CGSize(width: away * unit, height: -down * unit), blur: blur * unit, color: shade)
        context.addPath(shape.copy(using: &transform)!)
        context.setFillColor(color(0x000000))
        context.fillPath()
        context.restoreGState()
    }

    // Frame, with the standard soft drop shadow.
    context.saveGState()
    shadow(down: 20, blur: 50, color(0x000000, 0.26))
    context.addPath(body)
    context.setFillColor(color(0xE0E0E0))
    context.fillPath()
    context.restoreGState()
    fillVertical(context, body, [(40, color(0xE6E6E6)), (840, color(0xE0E0E0)), (1640, color(0xD4D4D4))])

    context.saveGState()
    context.addPath(body)
    context.clip()

    // Page.
    glow(page, down: 10, blur: 34, color(0x000000, 0.22))
    fillVertical(context, page, [(300, color(0xFFFFFF)), (840, color(0xFBFBFD)), (1400, color(0xF4F4F6)), (1530, color(0xF1F1F3)), (1576, color(0xE6E6E8))])

    // The corners' blue shade on the page, stronger under the top pair.
    for flipX in [false, true] {
        glow(mirrored(cornerSide, x: flipX, y: false), down: 44, blur: 120, color(0x1C6FD0, 0.28))
        glow(mirrored(cornerSide, x: flipX, y: true), down: 14, blur: 80, color(0x2A4F90, 0.16))
    }

    // Light under the scan line, then the beam above it.
    let beam: UInt32 = 0x1082FA
    glow(CGPath(rect: CGRect(x: 396, y: 1130, width: 888, height: 166), transform: nil), blur: 84, color(beam, 0.25))
    fillVertical(context, CGPath(rect: CGRect(x: 316, y: 480, width: 1048, height: 730), transform: nil), [
        (480, color(beam, 0)), (600, color(beam, 0.012)), (700, color(beam, 0.035)), (800, color(beam, 0.072)),
        (900, color(beam, 0.112)), (1000, color(beam, 0.158)), (1080, color(beam, 0.182)), (1210, color(beam, 0.2))
    ])

    // Text.
    context.setFillColor(color(0x1E3C5C, 0.115))
    for row in textRows {
        for bar in row.bars { fillBar(context, CGRect(x: bar.0, y: row.top, width: bar.1 - bar.0, height: 56)) }
    }

    // Scan line.
    let scanLine = CGPath(roundedRect: CGRect(x: 316, y: 1200, width: 1048, height: 36), cornerWidth: 18, cornerHeight: 18, transform: nil)
    glow(scanLine, down: 5, blur: 12, color(0x0A4FA8, 0.35))
    fillVertical(context, scanLine, [
        (1200, color(0x5A9FDF)), (1205, color(0x56A8E8)), (1211, color(0x6DC6FF)), (1216, color(0x66B9FF)),
        (1222, color(0x3C91EC)), (1228, color(0x1C69CA)), (1236, color(0x0A4FA6))
    ])
    context.restoreGState()

    // Capture corners: side first, then the front face.
    for flipY in [false, true] {
        for flipX in [false, true] {
            let side = mirrored(cornerSide, x: flipX, y: flipY), face = mirrored(cornerFace, x: flipX, y: flipY)
            context.saveGState()
            context.addPath(side)
            context.clip()
            context.setFillColor(color(flipY ? 0x0043D2 : 0x0049CA))
            context.fill(CGRect(x: 0, y: 0, width: 1680, height: 1680))
            // The round ends catch light.
            for end in [point(598, 196), point(196, 598)] {
                let center = point(flipX ? 1680 - end.x : end.x, flipY ? 1680 - end.y : end.y)
                let lit: UInt32 = flipY ? 0x0068F0 : 0x0080E4
                context.drawRadialGradient(gradient([(0, color(lit, 0.95)), (1, color(lit, 0))]), startCenter: center, startRadius: 0, endCenter: center, endRadius: 120, options: [])
            }
            context.addPath(side)
            context.setStrokeColor(color(0x0030A0, 0.55))
            context.setLineWidth(9)
            context.strokePath()
            context.restoreGState()

            fillVertical(context, face, [
                (40, color(0x0293FC)), (300, color(0x028DF9)), (540, color(0x0087FC)), (1140, color(0x0174FB)), (1500, color(0x006CF9)), (1640, color(0x0064F0))
            ])
            // A thin light rim on the face.
            context.saveGState()
            context.addPath(face)
            context.clip()
            context.addPath(face)
            context.setStrokeColor(color(0x5CB4FF, 0.28))
            context.setLineWidth(8)
            context.strokePath()
            context.restoreGState()
        }
    }
}

func renderPNG(pixels: Int) -> Data {
    let context = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.interpolationQuality = .high
    drawIcon(in: context, size: CGFloat(pixels))
    let rep = NSBitmapImageRep(cgImage: context.makeImage()!)
    return rep.representation(using: .png, properties: [:])!
}

struct Entry { let points: Int; let scale: Int }
let entries = [16, 32, 128, 256, 512].flatMap { [Entry(points: $0, scale: 1), Entry(points: $0, scale: 2)] }

try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
var images: [[String: String]] = []
for entry in entries {
    let filename = "icon_\(entry.points)x\(entry.points)\(entry.scale == 2 ? "@2x" : "").png"
    try renderPNG(pixels: entry.points * entry.scale).write(to: outputDirectory.appendingPathComponent(filename))
    images.append([
        "filename": filename,
        "idiom": "mac",
        "scale": "\(entry.scale)x",
        "size": "\(entry.points)x\(entry.points)"
    ])
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
let json = try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
try json.write(to: outputDirectory.appendingPathComponent("Contents.json"))
print("Wrote \(entries.count) icon images to \(outputDirectory.path)")
