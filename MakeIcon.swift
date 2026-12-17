// Draws the app icon (a rounded tile with a storage bar) as PNGs for an .iconset.
// Usage: swift MakeIcon.swift <output.iconset>
import AppKit

let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)

func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px)
    // Background tile (macOS icon grid: ~10% inset, ~22% corner radius)
    let tile = NSRect(x: s * 0.1, y: s * 0.1, width: s * 0.8, height: s * 0.8)
    let bg = NSBezierPath(roundedRect: tile, xRadius: s * 0.18, yRadius: s * 0.18)
    NSGradient(starting: NSColor(calibratedWhite: 0.22, alpha: 1),
               ending: NSColor(calibratedWhite: 0.08, alpha: 1))!.draw(in: bg, angle: -90)
    // Bar track + fill
    let track = NSRect(x: s * 0.22, y: s * 0.44, width: s * 0.56, height: s * 0.12)
    NSColor(white: 1, alpha: 0.15).setFill()
    NSBezierPath(roundedRect: track, xRadius: track.height / 2, yRadius: track.height / 2).fill()
    var fill = track; fill.size.width *= 0.62
    let fillPath = NSBezierPath(roundedRect: fill, xRadius: fill.height / 2, yRadius: fill.height / 2)
    NSGradient(starting: NSColor.systemGreen, ending: NSColor(calibratedRed: 0.2, green: 0.85, blue: 0.5, alpha: 1))!
        .draw(in: fillPath, angle: 0)
    // Label
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: s * 0.1, weight: .semibold),
        .foregroundColor: NSColor(white: 1, alpha: 0.85),
    ]
    NSAttributedString(string: "mac", attributes: attrs).draw(at: NSPoint(x: s * 0.22, y: s * 0.6))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for base in [16, 32, 128, 256, 512] {
    try! draw(base).write(to: URL(fileURLWithPath: "\(out)/icon_\(base)x\(base).png"))
    try! draw(base * 2).write(to: URL(fileURLWithPath: "\(out)/icon_\(base)x\(base)@2x.png"))
}
