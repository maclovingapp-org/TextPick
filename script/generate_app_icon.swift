#!/usr/bin/env swift
// Renders the app icon PNGs into the asset catalog.
// Usage: swift script/generate_app_icon.swift <path to AppIcon.appiconset>

import AppKit
import CoreGraphics

let outputDirectory = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "TextPick/Resources/Assets.xcassets/AppIcon.appiconset")

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

/// Draws the 1024-point master artwork in a macOS icon grid (824-point body, 100-point margin).
func drawIcon(in context: CGContext, size: CGFloat) {
    let unit = size / 1024
    context.scaleBy(x: unit, y: unit)

    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let bodyPath = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)

    // Soft drop shadow, as on standard macOS icons.
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: color(0x000000, 0.28))
    context.addPath(bodyPath)
    context.setFillColor(color(0xF4F6FA))
    context.fillPath()
    context.restoreGState()

    // Body: a quiet, light surface.
    context.saveGState()
    context.addPath(bodyPath)
    context.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [color(0xFFFFFF), color(0xE6EAF1)] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    context.restoreGState()

    // Hairline edge.
    context.addPath(CGPath(roundedRect: body.insetBy(dx: 1.5, dy: 1.5), cornerWidth: 184, cornerHeight: 184, transform: nil))
    context.setStrokeColor(color(0x000000, 0.08))
    context.setLineWidth(3)
    context.strokePath()

    // Text lines, with the middle line "selected".
    let lineColor = color(0x2B3140)
    let lines: [(x: CGFloat, y: CGFloat, width: CGFloat)] = [
        (300, 610, 424), (300, 500, 360), (300, 390, 400)
    ]
    let selection = CGRect(x: 272, y: 462, width: 416, height: 76)
    context.addPath(CGPath(roundedRect: selection, cornerWidth: 18, cornerHeight: 18, transform: nil))
    context.setFillColor(color(0x2F6BFF, 0.18))
    context.fillPath()

    for (index, line) in lines.enumerated() {
        let rect = CGRect(x: line.x, y: line.y - 20, width: line.width, height: 40)
        context.addPath(CGPath(roundedRect: rect, cornerWidth: 20, cornerHeight: 20, transform: nil))
        context.setFillColor(index == 1 ? color(0x2F6BFF) : lineColor)
        context.fillPath()
    }

    // Viewfinder corners.
    context.setStrokeColor(color(0x2F6BFF))
    context.setLineWidth(40)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    let inset: CGFloat = 212
    let arm: CGFloat = 120
    let low = inset, high = 1024 - inset
    let corners: [(CGPoint, CGPoint, CGPoint)] = [
        (CGPoint(x: low, y: high - arm), CGPoint(x: low, y: high), CGPoint(x: low + arm, y: high)),
        (CGPoint(x: high - arm, y: high), CGPoint(x: high, y: high), CGPoint(x: high, y: high - arm)),
        (CGPoint(x: high, y: low + arm), CGPoint(x: high, y: low), CGPoint(x: high - arm, y: low)),
        (CGPoint(x: low + arm, y: low), CGPoint(x: low, y: low), CGPoint(x: low, y: low + arm))
    ]
    for (start, corner, end) in corners {
        context.move(to: start)
        context.addLine(to: corner)
        context.addLine(to: end)
        context.strokePath()
    }
}

func renderPNG(pixels: Int) -> Data {
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    let context = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.interpolationQuality = .high
    drawIcon(in: context, size: CGFloat(pixels))
    let image = context.makeImage()!
    let rep = NSBitmapImageRep(cgImage: image)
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
