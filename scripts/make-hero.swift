#!/usr/bin/env swift
// Regenerates docs/hero.png: run from the repository root with `swift scripts/make-hero.swift`.
//
// The background is transparent and the laptop fades out towards the top, so the one image works on
// both GitHub's light and dark themes.
import AppKit

let canvas = NSSize(width: 1600, height: 920)
let centerX = canvas.width / 2

// The colours of the slide zones, and of the labels printed on them.
let brightnessTint = 0x22C58B
let brightnessLabel = 0x0B4D36
let volumeTint = 0x9B5CF6
let volumeLabel = 0x3C1E78

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat(hex >> 16 & 0xFF) / 255,
        green: CGFloat(hex >> 8 & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha)
}

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(canvas.width), pixelsHigh: Int(canvas.height), bitsPerSample: 8,
    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    .retagging(with: .sRGB)!
NSGraphicsContext.saveGraphicsState()
let cg = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
// Everything below is laid out from the top-left corner, which suits a keyboard's rows.
cg.translateBy(x: 0, y: canvas.height)
cg.scaleBy(x: 1, y: -1)
NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func gradient(_ stops: [(CGFloat, NSColor)]) -> CGGradient {
    CGGradient(colorsSpace: space, colors: stops.map(\.1.cgColor) as CFArray, locations: stops.map(\.0))!
}

func withShadow(_ shadowColor: NSColor, blur: CGFloat, y: CGFloat, draw: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = shadowColor
    shadow.shadowBlurRadius = blur
    shadow.shadowOffset = NSSize(width: 0, height: y)
    shadow.set()
    draw()
    NSGraphicsContext.restoreGraphicsState()
}

func fillVertically(_ path: NSBezierPath, _ top: NSColor, _ bottom: NSColor) {
    let bounds = path.bounds
    cg.saveGState()
    path.addClip()
    cg.drawLinearGradient(
        gradient([(0, top), (1, bottom)]),
        start: CGPoint(x: bounds.midX, y: bounds.minY), end: CGPoint(x: bounds.midX, y: bounds.maxY), options: [])
    cg.restoreGState()
}

/// Draws text around a point, with `align` choosing which part of the text sits on it.
func text(
    _ string: String, at point: CGPoint, size: CGFloat, weight: NSFont.Weight = .regular,
    color textColor: NSColor = color(0xFFFFFF, 0.9), kern: CGFloat = 0, align: CGFloat = 0.5,
    monospacedDigits: Bool = false
) {
    let attributed = NSAttributedString(string: string, attributes: [
        .font: monospacedDigits
            ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
            : NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: textColor,
        .kern: kern,
    ])
    let measured = attributed.size()
    attributed.draw(at: CGPoint(x: point.x - measured.width * align, y: point.y - measured.height / 2))
}

func symbol(_ name: String, at point: CGPoint, size: CGFloat, weight: NSFont.Weight, color symbolColor: NSColor) {
    let configuration = NSImage.SymbolConfiguration(pointSize: size, weight: weight)
        .applying(NSImage.SymbolConfiguration(paletteColors: [symbolColor]))
    let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)!.withSymbolConfiguration(configuration)!
    let frame = NSRect(
        x: point.x - image.size.width / 2, y: point.y - image.size.height / 2,
        width: image.size.width, height: image.size.height)
    image.draw(in: frame, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
}

// MARK: - The laptop

func drawDeck() {
    let outline = NSBezierPath(roundedRect: NSRect(x: 119, y: -300, width: 1362, height: 1150), xRadius: 104, yRadius: 104)
    withShadow(color(0x000000, 0.2), blur: 44, y: -20) {
        color(0xA2A4A7).setFill()
        outline.fill()
    }
    withShadow(color(0x000000, 0.2), blur: 8, y: -3) {
        color(0xA2A4A7).setFill()
        outline.fill()
    }

    // The chamfer: the top surface stops just short of the outline, furthest from it along the front.
    fillVertically(outline, color(0xD2D3D6), color(0x96989B))
    let surface = NSBezierPath(roundedRect: NSRect(x: 120.5, y: -300, width: 1359, height: 1145), xRadius: 102, yRadius: 102)
    fillVertically(surface, color(0xE8E9EB), color(0xDEDFE2))
    color(0xFFFFFF, 0.55).setStroke()
    surface.lineWidth = 1
    surface.stroke()

    // The light falls off slightly towards the sides.
    cg.saveGState()
    surface.addClip()
    cg.drawLinearGradient(
        gradient([(0, color(0x000000, 0.035)), (0.25, color(0x000000, 0)), (0.75, color(0x000000, 0)), (1, color(0x000000, 0.035))]),
        start: CGPoint(x: 119, y: 0), end: CGPoint(x: 1481, y: 0), options: [])
    cg.restoreGState()

    // The thumb scoop in the front edge.
    let scoop = NSBezierPath()
    scoop.move(to: NSPoint(x: centerX - 100, y: 846))
    scoop.curve(to: NSPoint(x: centerX - 84, y: 837), controlPoint1: NSPoint(x: centerX - 92, y: 846), controlPoint2: NSPoint(x: centerX - 92, y: 837))
    scoop.line(to: NSPoint(x: centerX + 84, y: 837))
    scoop.curve(to: NSPoint(x: centerX + 100, y: 846), controlPoint1: NSPoint(x: centerX + 92, y: 837), controlPoint2: NSPoint(x: centerX + 92, y: 846))
    scoop.close()
    fillVertically(scoop, color(0xD5D6D9), color(0xBEC0C3))
}

// MARK: - The keyboard

let keyWidth: CGFloat = 73.5
let keyGap: CGFloat = 8
let keyHeight: CGFloat = 72

enum Legend {
    case letter(String)
    case pair(String, String)
    case word(String, trailing: Bool)
    case modifier(glyph: String, word: String, trailing: Bool)
    case globe
    case blank
}

func drawKeycap(_ rect: NSRect) {
    let path = NSBezierPath(roundedRect: rect, xRadius: 9, yRadius: 9)
    fillVertically(path, color(0x3D3D40), color(0x27272A))
    color(0xFFFFFF, 0.05).setStroke()
    path.lineWidth = 1
    path.stroke()

    // The top edge catching the light.
    cg.saveGState()
    path.addClip()
    cg.drawLinearGradient(
        gradient([(0, color(0xFFFFFF, 0.1)), (1, color(0xFFFFFF, 0))]),
        start: CGPoint(x: 0, y: rect.minY), end: CGPoint(x: 0, y: rect.minY + 6), options: [])
    cg.restoreGState()
}

func draw(_ legend: Legend, in rect: NSRect) {
    let inset: CGFloat = 12
    let wordColor = color(0xFFFFFF, 0.78)
    switch legend {
    case let .letter(letter):
        text(letter, at: CGPoint(x: rect.midX, y: rect.midY), size: 21)
    case let .pair(upper, lower):
        text(upper, at: CGPoint(x: rect.midX, y: rect.minY + 24), size: 17)
        text(lower, at: CGPoint(x: rect.midX, y: rect.minY + 48), size: 17)
    case let .word(word, trailing):
        let x = trailing ? rect.maxX - inset : rect.minX + inset
        text(word, at: CGPoint(x: x, y: rect.minY + 56), size: 14.5, color: wordColor, align: trailing ? 1 : 0)
    case let .modifier(glyph, word, trailing):
        let x = trailing ? rect.maxX - inset : rect.minX + inset
        text(glyph, at: CGPoint(x: x, y: rect.minY + 35), size: 16, color: wordColor, align: trailing ? 1 : 0)
        text(word, at: CGPoint(x: x, y: rect.minY + 57), size: 14.5, color: wordColor, align: trailing ? 1 : 0)
    case .globe:
        symbol("globe", at: CGPoint(x: rect.minX + inset + 7, y: rect.minY + 35), size: 14, weight: .regular, color: wordColor)
        text("fn", at: CGPoint(x: rect.minX + inset, y: rect.minY + 57), size: 14.5, color: wordColor, align: 0)
    case .blank:
        break
    }
}

func drawArrow(in rect: NSRect, pointing direction: (x: CGFloat, y: CGFloat)) {
    let size: CGFloat = 5.5
    let tip = CGPoint(x: rect.midX + direction.x * size, y: rect.midY + direction.y * size)
    let side = CGPoint(x: direction.y * size, y: direction.x * size)
    let base = CGPoint(x: rect.midX - direction.x * size, y: rect.midY - direction.y * size)
    let triangle = NSBezierPath()
    triangle.move(to: tip)
    triangle.line(to: CGPoint(x: base.x + side.x, y: base.y + side.y))
    triangle.line(to: CGPoint(x: base.x - side.x, y: base.y - side.y))
    triangle.close()
    color(0xFFFFFF, 0.85).setFill()
    triangle.fill()
}

func drawKeyboard() {
    let well = NSBezierPath(roundedRect: NSRect(x: 201, y: -300, width: 1198, height: 650), xRadius: 18, yRadius: 18)
    color(0x0B0B0E).setFill()
    well.fill()

    func letters(_ string: String) -> [(Legend, CGFloat)] {
        string.map { (.letter(String($0)), keyWidth) }
    }
    func pair(_ upper: String, _ lower: String) -> (Legend, CGFloat) {
        (.pair(upper, lower), keyWidth)
    }
    let rows: [(y: CGFloat, keys: [(Legend, CGFloat)])] = [
        (20, [(.word("tab", trailing: false), 120.5)] + letters("QWERTYUIOP") + [pair("{", "["), pair("}", "]"), pair("|", "\\")]),
        (102, [(.word("caps lock", trailing: false), 137.75)] + letters("ASDFGHJKL") + [pair(":", ";"), pair("\"", "'"), (.word("return", trailing: true), 137.75)]),
        (185, [(.word("shift", trailing: false), 178.5)] + letters("ZXCVBNM") + [pair("<", ","), pair(">", "."), pair("?", "/"), (.word("shift", trailing: true), 178.5)]),
        (267, [
            (.globe, 84),
            (.modifier(glyph: "⌃", word: "control", trailing: false), 84),
            (.modifier(glyph: "⌥", word: "option", trailing: false), 84),
            (.modifier(glyph: "⌘", word: "command", trailing: false), 103),
            (.blank, 364),
            (.modifier(glyph: "⌘", word: "command", trailing: true), 103),
            (.modifier(glyph: "⌥", word: "option", trailing: true), 84),
        ]),
    ]
    for row in rows {
        var x: CGFloat = 210
        for (legend, width) in row.keys {
            let rect = NSRect(x: x, y: row.y, width: width, height: keyHeight)
            drawKeycap(rect)
            draw(legend, in: rect)
            x += width + keyGap
        }
    }

    // The arrow keys: half height, in an inverted T.
    let up = NSRect(x: 1247, y: 267, width: 68, height: 35)
    let left = NSRect(x: 1172, y: 306, width: 68, height: 33)
    let down = NSRect(x: 1247, y: 306, width: 68, height: 33)
    let right = NSRect(x: 1322, y: 306, width: 68, height: 33)
    for (rect, direction) in [(up, (CGFloat(0), CGFloat(-1))), (left, (-1, 0)), (down, (0, 1)), (right, (1, 0))] {
        drawKeycap(rect)
        drawArrow(in: rect, pointing: direction)
    }
}

// MARK: - The trackpad

/// One slide zone: a pale wash along the edge, deepening below the level the finger has set.
func drawZone(_ rect: NSRect, tint: Int, pale: CGFloat, deep: CGFloat, outerEdgeX: CGFloat, innerEdgeX: CGFloat, levelY: CGFloat) {
    func wash(_ alpha: CGFloat) -> CGGradient {
        gradient([(0, color(tint, alpha)), (0.55, color(tint, alpha * 0.55)), (1, color(tint, 0))])
    }
    let outerRounding = NSBezierPath(roundedRect: rect, xRadius: 14, yRadius: 14)
    cg.saveGState()
    outerRounding.addClip()
    cg.drawLinearGradient(
        wash(pale), start: CGPoint(x: outerEdgeX, y: 0), end: CGPoint(x: innerEdgeX, y: 0), options: [])

    cg.beginTransparencyLayer(auxiliaryInfo: nil)
    cg.drawLinearGradient(
        wash(deep), start: CGPoint(x: outerEdgeX, y: 0), end: CGPoint(x: innerEdgeX, y: 0), options: [])
    cg.setBlendMode(.destinationIn)
    cg.drawLinearGradient(
        gradient([(0, color(0x000000, 0)), (1, color(0x000000, 1))]),
        start: CGPoint(x: 0, y: levelY - 22), end: CGPoint(x: 0, y: levelY + 22),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    cg.endTransparencyLayer()
    cg.restoreGState()
}

func drawFinger(at point: CGPoint) {
    cg.drawRadialGradient(
        gradient([(0, color(volumeLabel, 0.36)), (0.5, color(volumeLabel, 0.24)), (1, color(volumeLabel, 0))]),
        startCenter: point, startRadius: 0, endCenter: point, endRadius: 56, options: [])
    let contact = NSBezierPath(ovalIn: NSRect(x: point.x - 27, y: point.y - 33, width: 54, height: 66))
    cg.saveGState()
    contact.addClip()
    cg.drawRadialGradient(
        gradient([(0, color(volumeLabel, 0.3)), (1, color(volumeLabel, 0.08))]),
        startCenter: point, startRadius: 0, endCenter: point, endRadius: 33, options: [])
    cg.restoreGState()
    color(0xFFFFFF, 0.4).setStroke()
    contact.lineWidth = 1.5
    contact.stroke()
}

func verticalLabel(_ string: String, at point: CGPoint, angle: CGFloat, color labelColor: NSColor) {
    cg.saveGState()
    cg.translateBy(x: point.x, y: point.y)
    cg.rotate(by: angle)
    text(string, at: .zero, size: 25, weight: .medium, color: labelColor, kern: 1.2)
    cg.restoreGState()
}

func drawTrackpad(brightnessLevelY: CGFloat, volumeLevelY: CGFloat) {
    let pad = NSRect(x: 473, y: 385, width: 654, height: 419)
    let path = NSBezierPath(roundedRect: pad, xRadius: 22, yRadius: 22)
    fillVertically(path, color(0xEFF0F1), color(0xE5E5E9))
    color(0xB6B7BA).setStroke()
    path.lineWidth = 1.5
    path.stroke()
    // The chamfer catching the light just inside the edge.
    color(0xFFFFFF, 0.6).setStroke()
    let chamfer = NSBezierPath(roundedRect: pad.insetBy(dx: 1.5, dy: 1.5), xRadius: 20.5, yRadius: 20.5)
    chamfer.lineWidth = 1
    chamfer.stroke()

    let zoneWidth: CGFloat = 78
    let zoneInset: CGFloat = 16
    let zoneY = pad.minY + 25
    let zoneHeight = pad.height - 50
    let leftZone = NSRect(x: pad.minX + zoneInset, y: zoneY, width: zoneWidth, height: zoneHeight)
    let rightZone = NSRect(x: pad.maxX - zoneInset - zoneWidth, y: zoneY, width: zoneWidth, height: zoneHeight)
    drawZone(leftZone, tint: brightnessTint, pale: 0.2, deep: 0.32, outerEdgeX: leftZone.minX, innerEdgeX: leftZone.maxX, levelY: brightnessLevelY)
    drawZone(rightZone, tint: volumeTint, pale: 0.2, deep: 0.32, outerEdgeX: rightZone.maxX, innerEdgeX: rightZone.minX, levelY: volumeLevelY)

    let labelY = pad.minY + 305
    verticalLabel("Brightness", at: CGPoint(x: leftZone.minX + 30, y: labelY), angle: -.pi / 2, color: color(brightnessLabel, 0.72))
    verticalLabel("Volume", at: CGPoint(x: rightZone.maxX - 30, y: labelY), angle: .pi / 2, color: color(volumeLabel, 0.72))

    drawFinger(at: CGPoint(x: rightZone.midX, y: volumeLevelY))
}

// MARK: - The overlay

/// The app's real overlay, from the same measurements as `LevelHUD` and `LevelView` at twice their size.
func drawOverlay(level: CGFloat, x: CGFloat, y: CGFloat) {
    let scale: CGFloat = 2
    let padding = 12 * scale
    let trackWidth = 6 * scale
    let labelHeight = 16 * scale
    let iconHeight = 18 * scale
    let gap = 8 * scale

    let frame = NSRect(x: x, y: y, width: 44 * scale, height: 208 * scale)
    let path = NSBezierPath(roundedRect: frame, xRadius: 22 * scale, yRadius: 22 * scale)
    withShadow(color(0x000000, 0.28), blur: 30, y: -10) {
        color(0x2E2E32).setFill()
        path.fill()
    }
    fillVertically(path, color(0x3A3A3F), color(0x26262A))
    // On macOS 26 this is Liquid Glass, whose rim catches the light most strongly at the top.
    let rim = NSBezierPath(roundedRect: frame.insetBy(dx: 0.75, dy: 0.75), xRadius: 22 * scale - 0.75, yRadius: 22 * scale - 0.75)
    rim.lineWidth = 1.5
    cg.saveGState()
    cg.beginTransparencyLayer(auxiliaryInfo: nil)
    color(0xFFFFFF).setStroke()
    rim.stroke()
    cg.setBlendMode(.sourceIn)
    cg.drawLinearGradient(
        gradient([(0, color(0xFFFFFF, 0.5)), (0.3, color(0xFFFFFF, 0.14)), (1, color(0xFFFFFF, 0.2))]),
        start: CGPoint(x: 0, y: frame.minY), end: CGPoint(x: 0, y: frame.maxY), options: [])
    cg.endTransparencyLayer()
    cg.restoreGState()

    let label = "\(Int((level * 100).rounded()))%"
    text(label, at: CGPoint(x: frame.midX, y: frame.minY + padding + labelHeight / 2), size: 11 * scale, weight: .semibold, color: color(0xFFFFFF, 0.92), monospacedDigits: true)
    let icon = level < 0.34 ? "speaker.wave.1.fill" : level < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
    symbol(icon, at: CGPoint(x: frame.midX, y: frame.maxY - padding - iconHeight / 2), size: 13 * scale, weight: .semibold, color: color(0xFFFFFF, 0.92))

    let trackTop = frame.minY + padding + labelHeight + gap
    let trackBottom = frame.maxY - padding - iconHeight - gap
    let track = NSRect(x: frame.midX - trackWidth / 2, y: trackTop, width: trackWidth, height: trackBottom - trackTop)
    let trackPath = NSBezierPath(roundedRect: track, xRadius: trackWidth / 2, yRadius: trackWidth / 2)
    cg.saveGState()
    trackPath.addClip()
    color(0xFFFFFF, 0.26).setFill()
    track.fill()
    color(0xFFFFFF, 0.92).setFill()
    NSRect(x: track.minX, y: trackBottom - track.height * level, width: trackWidth, height: track.height * level).fill()
    cg.restoreGState()
}

// MARK: - Composition

// A faint ambient glow beside the laptop, fading out before it reaches the edges of the image.
let glow = CGSize(width: 165, height: 330)
for (x, tint) in [(glow.width, brightnessTint), (canvas.width - glow.width, volumeTint)] {
    cg.saveGState()
    cg.translateBy(x: x, y: glow.height)
    cg.scaleBy(x: 1, y: glow.height / glow.width)
    cg.drawRadialGradient(
        gradient([(0, color(tint, 0.16)), (1, color(tint, 0))]),
        startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: glow.width, options: [])
    cg.restoreGState()
}

let volumeLevel: CGFloat = 0.6
let zoneTop: CGFloat = 410
let zoneHeight: CGFloat = 369
let volumeLevelY = zoneTop + zoneHeight * (1 - volumeLevel)

cg.beginTransparencyLayer(auxiliaryInfo: nil)
drawDeck()
drawKeyboard()
cg.setBlendMode(.destinationIn)
cg.drawLinearGradient(
    gradient([(0, color(0x000000, 0)), (0.1, color(0x000000, 0.2)), (0.35, color(0x000000, 0.5)), (0.65, color(0x000000, 0.82)), (1, color(0x000000, 1))]),
    start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: 232), options: [.drawsAfterEndLocation])
cg.endTransparencyLayer()

drawTrackpad(brightnessLevelY: 575, volumeLevelY: volumeLevelY)
// Beside the trackpad, level with it, so the top of the overlay's fill lines up with the finger.
drawOverlay(level: volumeLevel, x: canvas.width - 252 - 88, y: 378)

NSGraphicsContext.restoreGraphicsState()

let output = URL(fileURLWithPath: "docs/hero.png")
try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
try rep.representation(using: .png, properties: [:])!.write(to: output)
