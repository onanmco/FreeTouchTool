import AppKit

func drawIcon(_ size: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                                 bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                 isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
                                 bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    defer { NSGraphicsContext.restoreGraphicsState() }
    let scale = CGFloat(size) / 1024
    NSGraphicsContext.current?.cgContext.scaleBy(x: scale, y: scale)
    let plate = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824),
                             xRadius: 182, yRadius: 182)
    NSGradient(starting: NSColor(srgbRed: 0.13, green: 0.8, blue: 0.82, alpha: 1),
               ending: NSColor(srgbRed: 0.12, green: 0.23, blue: 0.78, alpha: 1))!
        .draw(in: plate, angle: -75)
    let pad = NSBezierPath(roundedRect: NSRect(x: 207, y: 295, width: 610, height: 434),
                           xRadius: 60, yRadius: 60)
    NSColor.white.withAlphaComponent(0.86).setStroke()
    pad.lineWidth = 31
    pad.stroke()
    for x in [350, 512, 674] {
        let y = x == 512 ? 584 : 514
        let trail = NSBezierPath(roundedRect: NSRect(x: x - 53, y: y - 127, width: 106, height: 180),
                                 xRadius: 53, yRadius: 53)
        NSGradient(starting: .white.withAlphaComponent(0.6), ending: .white.withAlphaComponent(0))!
            .draw(in: trail, angle: -90)
        NSColor.white.setFill()
        NSBezierPath(ovalIn: NSRect(x: x - 53, y: y - 53, width: 106, height: 106)).fill()
    }
    return bitmap.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    for factor in [1, 2] {
        let suffix = factor == 2 ? "@2x" : ""
        let name = "build/FreeTouchTool.iconset/icon_\(size)x\(size)\(suffix).png"
        try drawIcon(size * factor).write(to: URL(fileURLWithPath: name))
    }
}
