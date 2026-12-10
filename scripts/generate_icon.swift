#!/usr/bin/env swift
import AppKit
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate_icon.swift <output_icns_path> [preview_png_path]\n", stderr)
    exit(1)
}

let outputICNS = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: outputICNS.deletingLastPathComponent(), withIntermediateDirectories: true)

func renderIcon(size: Int) -> NSBitmapImageRep {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!

    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    cg.clear(CGRect(x: 0, y: 0, width: s, height: s))

    let margin = s * 0.08
    let cardRect = CGRect(x: margin, y: margin, width: s - margin * 2, height: s - margin * 2)
    let cornerRadius = cardRect.width * 0.23
    let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: cornerRadius, yRadius: cornerRadius)

    cardPath.addClip()

    // Deep cobalt-to-midnight-cyan sleek hardware gradient
    let bgGradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.13, green: 0.22, blue: 0.44, alpha: 1.0),
        NSColor(calibratedRed: 0.08, green: 0.38, blue: 0.86, alpha: 1.0),
        NSColor(calibratedRed: 0.06, green: 0.62, blue: 0.90, alpha: 1.0)
    ])!
    bgGradient.draw(in: cardRect, angle: -55)

    // Subtle radial top glow
    let cw = cardRect.width
    let ch = cardRect.height
    let sheenRect = CGRect(x: cardRect.minX - cw * 0.1, y: cardRect.midY + ch * 0.08, width: cw * 1.2, height: ch * 0.62)
    NSColor.white.withAlphaComponent(0.11).setFill()
    NSBezierPath(ovalIn: sheenRect).fill()

    // Keycap base (3D skirt / shadow body)
    let baseW = cw * 0.68
    let baseH = ch * 0.64
    let baseRect = CGRect(
        x: cardRect.midX - baseW * 0.5,
        y: cardRect.midY - baseH * 0.5 - ch * 0.015,
        width: baseW,
        height: baseH
    )
    let baseRadius = baseW * 0.22

    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -s * 0.025),
        blur: s * 0.05,
        color: NSColor.black.withAlphaComponent(0.32).cgColor
    )
    let basePath = NSBezierPath(roundedRect: baseRect, xRadius: baseRadius, yRadius: baseRadius)
    let skirtGradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.80, green: 0.86, blue: 0.94, alpha: 1.0),
        NSColor(calibratedRed: 0.64, green: 0.72, blue: 0.84, alpha: 1.0)
    ])!
    skirtGradient.draw(in: basePath, angle: -90)
    cg.restoreGState()

    // Keycap top surface (slightly inset and shifted up for crisp mechanical keycap depth)
    let topW = baseW * 0.88
    let topH = baseH * 0.84
    let topRect = CGRect(
        x: baseRect.midX - topW * 0.5,
        y: baseRect.maxY - topH - baseH * 0.045,
        width: topW,
        height: topH
    )
    let topRadius = topW * 0.19
    let topPath = NSBezierPath(roundedRect: topRect, xRadius: topRadius, yRadius: topRadius)
    let topGradient = NSGradient(colors: [
        NSColor(calibratedRed: 1.00, green: 1.00, blue: 1.00, alpha: 1.0),
        NSColor(calibratedRed: 0.93, green: 0.96, blue: 1.00, alpha: 1.0)
    ])!
    topGradient.draw(in: topPath, angle: -90)

    // Crisp specular edge on keycap top face
    NSColor.white.withAlphaComponent(0.90).setStroke()
    topPath.lineWidth = max(1.0, cw * 0.012)
    topPath.stroke()

    // Status LED indicator dot on top-left of keycap (classic Mac keyboard touch)
    let ledSize = topW * 0.11
    let ledRect = CGRect(
        x: topRect.minX + topW * 0.13,
        y: topRect.maxY - topH * 0.15 - ledSize,
        width: ledSize,
        height: ledSize
    )
    cg.saveGState()
    cg.setShadow(
        offset: .zero,
        blur: max(1.0, ledSize * 0.45),
        color: NSColor(calibratedRed: 0.10, green: 0.84, blue: 0.54, alpha: 0.75).cgColor
    )
    NSColor(calibratedRed: 0.12, green: 0.82, blue: 0.52, alpha: 1.0).setFill()
    NSBezierPath(ovalIn: ledRect).fill()
    cg.restoreGState()

    // Shift symbol (⇧) centered on keycap face
    let cx = topRect.midX
    let cy = topRect.midY - topH * 0.02
    let symW = topW * 0.46
    let symH = topH * 0.50
    let stemW = symW * 0.40
    let headBottomY = cy + symH * 0.02
    let topY = cy + symH * 0.50
    let bottomY = cy - symH * 0.48

    let shiftPath = NSBezierPath()
    shiftPath.move(to: CGPoint(x: cx, y: topY))
    shiftPath.line(to: CGPoint(x: cx + symW * 0.5, y: headBottomY))
    shiftPath.line(to: CGPoint(x: cx + stemW * 0.5, y: headBottomY))
    shiftPath.line(to: CGPoint(x: cx + stemW * 0.5, y: bottomY))
    shiftPath.line(to: CGPoint(x: cx - stemW * 0.5, y: bottomY))
    shiftPath.line(to: CGPoint(x: cx - stemW * 0.5, y: headBottomY))
    shiftPath.line(to: CGPoint(x: cx - symW * 0.5, y: headBottomY))
    shiftPath.close()

    shiftPath.lineJoinStyle = .round
    shiftPath.lineCapStyle = .round
    shiftPath.lineWidth = max(1.6, topW * 0.085)

    // Subtle soft blue fill inside the hollow Shift outline
    NSColor(calibratedRed: 0.08, green: 0.48, blue: 0.96, alpha: 0.14).setFill()
    shiftPath.fill()
    NSColor(calibratedRed: 0.08, green: 0.42, blue: 0.94, alpha: 1.0).setStroke()
    shiftPath.stroke()

    // Subtle outer glass rim
    let rim = NSBezierPath(roundedRect: cardRect.insetBy(dx: cw * 0.01, dy: cw * 0.01), xRadius: cornerRadius * 0.96, yRadius: cornerRadius * 0.96)
    rim.lineWidth = max(1.0, cw * 0.014)
    NSColor.white.withAlphaComponent(0.24).setStroke()
    rim.stroke()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let icnsChunks: [(String, Int)] = [
    ("icp4", 16),
    ("icp5", 32),
    ("icp6", 64),
    ("ic07", 128),
    ("ic08", 256),
    ("ic09", 512),
    ("ic10", 1024),
    ("ic11", 32),
    ("ic12", 64),
    ("ic13", 256),
    ("ic14", 512)
]

var pngCache: [Int: Data] = [:]
var body = Data()

for (chunkType, px) in icnsChunks {
    let pngData: Data
    if let cached = pngCache[px] {
        pngData = cached
    } else {
        let rep = renderIcon(size: px)
        guard let encoded = rep.representation(using: .png, properties: [:]) else {
            fputs("Failed to encode PNG for size \(px)\n", stderr)
            exit(1)
        }
        pngCache[px] = encoded
        pngData = encoded
    }

    body.append(contentsOf: chunkType.utf8)
    var chunkLength = UInt32(8 + pngData.count).bigEndian
    withUnsafeBytes(of: &chunkLength) { body.append(contentsOf: $0) }
    body.append(pngData)
}

var icnsData = Data()
icnsData.append(contentsOf: "icns".utf8)
var totalLength = UInt32(8 + body.count).bigEndian
withUnsafeBytes(of: &totalLength) { icnsData.append(contentsOf: $0) }
icnsData.append(body)

try icnsData.write(to: outputICNS, options: [.atomic])

if CommandLine.arguments.count >= 3, let previewPNG = pngCache[512] {
    try previewPNG.write(to: URL(fileURLWithPath: CommandLine.arguments[2]), options: [.atomic])
}
