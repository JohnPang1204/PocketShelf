// Draws PocketShelf's app icon at every size macOS needs and writes an .iconset folder.
// Usage: swift Scripts/make_icon.swift <output.iconset>
import AppKit

let outDir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.iconset")
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

func drawIcon(pixels: Int) -> Data? {
    let s = CGFloat(pixels)
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                     bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    // Rounded-square background with a teal → indigo gradient
    let inset = s * 0.09
    let bg = NSRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let bgPath = NSBezierPath(roundedRect: bg, xRadius: bg.width * 0.225, yRadius: bg.width * 0.225)
    NSGradient(colors: [NSColor(calibratedRed: 0.16, green: 0.78, blue: 0.72, alpha: 1),
                        NSColor(calibratedRed: 0.29, green: 0.33, blue: 0.93, alpha: 1)])?
        .draw(in: bgPath, angle: -60)

    // Three stacked "cards" (the shelf)
    let cardW = bg.width * 0.42, cardH = bg.width * 0.50
    let centre = NSPoint(x: bg.midX, y: bg.midY + bg.height * 0.06)
    let specs: [(dx: CGFloat, rot: CGFloat, alpha: CGFloat)] = [(-0.10, 12, 0.55), (0.10, -10, 0.75), (0, 0, 1)]
    for spec in specs {
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.saveGState()
        ctx.translateBy(x: centre.x + bg.width * spec.dx, y: centre.y)
        ctx.rotate(by: spec.rot * .pi / 180)
        let card = NSRect(x: -cardW / 2, y: -cardH / 2, width: cardW, height: cardH)
        let shadow = NSShadow()
        shadow.shadowBlurRadius = s * 0.02
        shadow.shadowOffset = NSSize(width: 0, height: -s * 0.008)
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.25)
        shadow.set()
        NSColor.white.withAlphaComponent(spec.alpha).setFill()
        NSBezierPath(roundedRect: card, xRadius: cardW * 0.12, yRadius: cardW * 0.12).fill()
        ctx.restoreGState()
    }

    // Shelf tray along the bottom
    let tray = NSRect(x: bg.minX + bg.width * 0.18, y: bg.minY + bg.height * 0.14,
                      width: bg.width * 0.64, height: bg.height * 0.07)
    NSColor.white.withAlphaComponent(0.92).setFill()
    NSBezierPath(roundedRect: tray, xRadius: tray.height / 2, yRadius: tray.height / 2).fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let sizes: [(name: String, px: Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]
for (name, px) in sizes {
    if let data = drawIcon(pixels: px) {
        try? data.write(to: outDir.appendingPathComponent("\(name).png"))
    }
}
print("Wrote \(outDir.path)")
