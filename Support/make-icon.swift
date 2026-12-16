// Draws the app icon: swift Support/make-icon.swift <output.iconset>
import AppKit
let out = CommandLine.arguments[1]
try! FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px) / 1024
    let t = NSAffineTransform(); t.scale(by: s); t.concat()
    let body = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGradient(colors: [NSColor(red: 0.80, green: 0.55, blue: 0.42, alpha: 1), NSColor(red: 0.22, green: 0.43, blue: 0.50, alpha: 1),
                        NSColor(red: 0.07, green: 0.17, blue: 0.27, alpha: 1)], atLocations: [0, 0.45, 1], colorSpace: .sRGB)!.draw(in: body, angle: 80)
    // The menu bar: a pill with the chevron leading two tidy dots.
    NSColor.white.withAlphaComponent(0.2).setFill()
    NSBezierPath(roundedRect: NSRect(x: 212, y: 392, width: 600, height: 240), xRadius: 120, yRadius: 120).fill()
    let chevron = NSBezierPath(); chevron.move(to: NSPoint(x: 402, y: 592)); chevron.line(to: NSPoint(x: 322, y: 512)); chevron.line(to: NSPoint(x: 402, y: 432))
    chevron.lineWidth = 46; chevron.lineCapStyle = .round; chevron.lineJoinStyle = .round
    NSColor.white.setStroke(); chevron.stroke()
    for (x, a) in [(CGFloat(548), 0.95), (688, 0.95)] { NSColor.white.withAlphaComponent(a).setFill(); NSBezierPath(ovalIn: NSRect(x: x - 38, y: 474, width: 76, height: 76)).fill() }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}
for base in [16, 32, 128, 256, 512] { for scale in [1, 2] {
    try! draw(base * scale).write(to: URL(fileURLWithPath: "\(out)/icon_\(base)x\(base)\(scale == 2 ? "@2x" : "").png")) } }
