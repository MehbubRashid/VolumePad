#!/usr/bin/env swift
// Regenerates Resources/AppIcon.icns: run from the repository root with `swift scripts/make-icon.swift`.
import AppKit

func drawIcon(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let scale = CGFloat(pixels) / 1024
    NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)

    // Apple's icon grid: an 824pt rounded square centred on a 1024pt canvas.
    let plate = NSRect(x: 100, y: 100, width: 824, height: 824)
    let platePath = NSBezierPath(roundedRect: plate, xRadius: 185, yRadius: 185)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    shadow.shadowBlurRadius = 24
    shadow.set()
    NSColor(calibratedRed: 0.13, green: 0.14, blue: 0.17, alpha: 1).setFill()
    platePath.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(
        starting: NSColor(calibratedRed: 0.27, green: 0.29, blue: 0.34, alpha: 1),
        ending: NSColor(calibratedRed: 0.11, green: 0.12, blue: 0.15, alpha: 1))!
        .draw(in: platePath, angle: -90)

    // The trackpad.
    let pad = NSRect(x: 212, y: 302, width: 600, height: 420)
    let padPath = NSBezierPath(roundedRect: pad, xRadius: 56, yRadius: 56)
    NSGradient(
        starting: NSColor(white: 0.93, alpha: 1),
        ending: NSColor(white: 0.74, alpha: 1))!
        .draw(in: padPath, angle: -90)

    // The slider along its right edge, filled to a level.
    let track = NSRect(x: 696, y: 344, width: 60, height: 336)
    NSColor(white: 0.45, alpha: 0.35).setFill()
    NSBezierPath(roundedRect: track, xRadius: 30, yRadius: 30).fill()
    let level = NSRect(x: 696, y: 344, width: 60, height: 216)
    NSGradient(
        starting: NSColor(calibratedRed: 0.20, green: 0.62, blue: 1.00, alpha: 1),
        ending: NSColor(calibratedRed: 0.04, green: 0.38, blue: 0.95, alpha: 1))!
        .draw(in: NSBezierPath(roundedRect: level, xRadius: 30, yRadius: 30), angle: -90)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("VolumePad-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconset) }

for points in [16, 32, 128, 256, 512] {
    try drawIcon(pixels: points).write(to: iconset.appendingPathComponent("icon_\(points)x\(points).png"))
    try drawIcon(pixels: points * 2).write(to: iconset.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", "Resources/AppIcon.icns"]
try iconutil.run()
iconutil.waitUntilExit()
exit(iconutil.terminationStatus)
