#!/usr/bin/env swift
//
// Generates the macOS AppIcon.appiconset PNGs (and its Contents.json) from code, so the
// app ships with a real Finder/Dock/Launchpad icon instead of the generic placeholder.
//
// The art matches AppDelegate.setDockIcon(): a blue → indigo squircle with a white
// `shield.checkered` SF Symbol.
//
// Run from ReviewAppPermsSwift/:  swift generate_appicon.swift
//
import AppKit

let appiconset = "ReviewAppPerms/Assets.xcassets/AppIcon.appiconset"

/// Renders the app icon at the given pixel dimension into an RGBA bitmap.
func makeIcon(pixels: Int) -> NSBitmapImageRep {
    let size = CGFloat(pixels)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0
    )!
    rep.size = NSSize(width: size, height: size)

    NSGraphicsContext.saveGraphicsState()
    let gctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = gctx
    let ctx = gctx.cgContext

    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    // ~8% transparent padding, Apple-style squircle corner radius.
    let squircle = rect.insetBy(dx: size * 0.08, dy: size * 0.08)
    let radius = squircle.width * 0.2237
    let path = CGPath(roundedRect: squircle, cornerWidth: radius, cornerHeight: radius, transform: nil)

    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    let colors = [NSColor.systemBlue.cgColor, NSColor.systemIndigo.cgColor] as CFArray
    let gradient = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: colors, locations: [0, 1]
    )!
    ctx.drawLinearGradient(
        gradient,
        start: CGPoint(x: squircle.minX, y: squircle.maxY),
        end:   CGPoint(x: squircle.maxX, y: squircle.minY),
        options: []
    )
    ctx.restoreGState()

    let config = NSImage.SymbolConfiguration(pointSize: size * 0.5, weight: .medium)
        .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
    if let symbol = NSImage(systemSymbolName: "shield.checkered", accessibilityDescription: nil),
       let configured = symbol.withSymbolConfiguration(config) {
        let s = configured.size
        configured.draw(
            at: CGPoint(x: (size - s.width) / 2, y: (size - s.height) / 2),
            from: .zero, operation: .sourceOver, fraction: 1.0
        )
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func writePNG(_ rep: NSBitmapImageRep, to path: String) {
    guard let data = rep.representation(using: .png, properties: [:]) else { return }
    try? data.write(to: URL(fileURLWithPath: path))
}

// (filename, pixel dimension)
let specs: [(name: String, px: Int)] = [
    ("icon_16.png", 16),   ("icon_16@2x.png", 32),
    ("icon_32.png", 32),   ("icon_32@2x.png", 64),
    ("icon_128.png", 128), ("icon_128@2x.png", 256),
    ("icon_256.png", 256), ("icon_256@2x.png", 512),
    ("icon_512.png", 512), ("icon_512@2x.png", 1024),
]

try? FileManager.default.createDirectory(atPath: appiconset, withIntermediateDirectories: true)

for spec in specs {
    writePNG(makeIcon(pixels: spec.px), to: "\(appiconset)/\(spec.name)")
    print("  wrote \(spec.name) (\(spec.px)px)")
}

let contents = """
{
  "images" : [
    { "idiom" : "mac", "scale" : "1x", "size" : "16x16",   "filename" : "icon_16.png" },
    { "idiom" : "mac", "scale" : "2x", "size" : "16x16",   "filename" : "icon_16@2x.png" },
    { "idiom" : "mac", "scale" : "1x", "size" : "32x32",   "filename" : "icon_32.png" },
    { "idiom" : "mac", "scale" : "2x", "size" : "32x32",   "filename" : "icon_32@2x.png" },
    { "idiom" : "mac", "scale" : "1x", "size" : "128x128", "filename" : "icon_128.png" },
    { "idiom" : "mac", "scale" : "2x", "size" : "128x128", "filename" : "icon_128@2x.png" },
    { "idiom" : "mac", "scale" : "1x", "size" : "256x256", "filename" : "icon_256.png" },
    { "idiom" : "mac", "scale" : "2x", "size" : "256x256", "filename" : "icon_256@2x.png" },
    { "idiom" : "mac", "scale" : "1x", "size" : "512x512", "filename" : "icon_512.png" },
    { "idiom" : "mac", "scale" : "2x", "size" : "512x512", "filename" : "icon_512@2x.png" }
  ],
  "info" : { "author" : "reviewAppPerms", "version" : 1 }
}
"""
try? contents.write(toFile: "\(appiconset)/Contents.json", atomically: true, encoding: .utf8)
print("  wrote Contents.json")
print("Done. App icon generated in \(appiconset)")
