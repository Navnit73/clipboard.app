#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

// Generates a crisp Clip Blue macOS AppIcon.iconset using CoreGraphics.
let outputDir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "build/AppIcon.iconset")
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

func renderIcon(size: Int) -> Data {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
        isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext

    // Calm Clip Blue rounded squircle background (#3B6CF6 -> #2F58D4)
    let inset = s * 0.08
    let bgRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let bgPath = NSBezierPath(roundedRect: bgRect, xRadius: s * 0.22, yRadius: s * 0.22)
    ctx.saveGState()
    bgPath.addClip()
    let colors = [
        NSColor(srgbRed: 0x3B / 255.0, green: 0x6C / 255.0, blue: 0xF6 / 255.0, alpha: 1).cgColor,
        NSColor(srgbRed: 0x2F / 255.0, green: 0x58 / 255.0, blue: 0xD4 / 255.0, alpha: 1).cgColor,
    ] as CFArray
    let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: s / 2, y: s), end: CGPoint(x: s / 2, y: 0), options: [])
    ctx.restoreGState()

    // Clipboard board card (clean white surface)
    let cardW = s * 0.50
    let cardH = s * 0.58
    let cardX = (s - cardW) / 2
    let cardY = s * 0.17
    NSColor.white.setFill()
    NSBezierPath(roundedRect: CGRect(x: cardX, y: cardY, width: cardW, height: cardH), xRadius: s * 0.07, yRadius: s * 0.07).fill()

    // Top clip clasp
    let clipW = s * 0.24
    let clipH = s * 0.11
    let clipRect = CGRect(x: (s - clipW) / 2, y: cardY + cardH - clipH * 0.55, width: clipW, height: clipH)
    NSColor(srgbRed: 0xE8 / 255.0, green: 0xEE / 255.0, blue: 0xFE / 255.0, alpha: 1).setFill()
    NSBezierPath(roundedRect: clipRect, xRadius: s * 0.04, yRadius: s * 0.04).fill()

    // Subtle text lines on the clipboard
    let lineColor = NSColor(srgbRed: 0x3B / 255.0, green: 0x6C / 255.0, blue: 0xF6 / 255.0, alpha: 0.28)
    lineColor.setFill()
    let lx = cardX + cardW * 0.16
    let lw = cardW * 0.68
    let lh = max(1, s * 0.045)
    NSBezierPath(roundedRect: CGRect(x: lx, y: cardY + cardH * 0.58, width: lw, height: lh), xRadius: lh / 2, yRadius: lh / 2).fill()
    NSBezierPath(roundedRect: CGRect(x: lx, y: cardY + cardH * 0.41, width: lw * 0.80, height: lh), xRadius: lh / 2, yRadius: lh / 2).fill()
    NSBezierPath(roundedRect: CGRect(x: lx, y: cardY + cardH * 0.24, width: lw * 0.55, height: lh), xRadius: lh / 2, yRadius: lh / 2).fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for (name, px) in specs {
    try renderIcon(size: px).write(to: outputDir.appendingPathComponent(name))
}
print("Generated iconset in \(outputDir.path)")
