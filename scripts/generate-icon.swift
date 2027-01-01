import AppKit
import CoreGraphics

for size in [120, 180] {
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
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = context
    let cg = context.cgContext
    cg.clear(CGRect(x: 0, y: 0, width: size, height: size))
    let colors = [
        NSColor(calibratedRed: 0.03, green: 0.68, blue: 0.73, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.10, green: 0.36, blue: 0.68, alpha: 1).cgColor
    ] as CFArray
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
    cg.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size), end: CGPoint(x: size, y: 0), options: [])
    let font = NSFont.systemFont(ofSize: CGFloat(size) * 0.52, weight: .heavy)
    let text = NSAttributedString(string: "抽", attributes: [.font: font, .foregroundColor: NSColor.white])
    let textSize = text.size()
    text.draw(at: CGPoint(x: (CGFloat(size) - textSize.width) / 2, y: (CGFloat(size) - textSize.height) / 2 - CGFloat(size) * 0.015))
    context.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
    let filename = size == 120 ? "AppIcon60x60@2x.png" : "AppIcon60x60@3x.png"
    try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: filename))
}
