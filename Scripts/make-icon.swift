import AppKit
import Foundation

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    fputs("Usage: swift Scripts/make-icon.swift <output-iconset>\n", stderr)
    exit(2)
}

let output = URL(fileURLWithPath: arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(calibratedRed: red, green: green, blue: blue, alpha: alpha)
}

func drawIcon(pixelSize: Int, to url: URL) throws {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ), let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
        throw NSError(domain: "CompareTestResultsIcon", code: 1)
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    let scale = CGFloat(pixelSize) / 1024
    context.cgContext.scaleBy(x: scale, y: scale)

    let background = NSBezierPath(roundedRect: NSRect(x: 32, y: 32, width: 960, height: 960), xRadius: 220, yRadius: 220)
    NSGradient(colors: [
        color(0.09, 0.11, 0.28),
        color(0.20, 0.29, 0.66),
        color(0.32, 0.47, 0.95)
    ])?.draw(in: background, angle: 125)

    let shine = NSBezierPath(roundedRect: NSRect(x: 32, y: 272, width: 960, height: 720), xRadius: 220, yRadius: 220)
    NSGradient(colors: [color(1, 1, 1, 0), color(1, 1, 1, 0.25)])?.draw(in: shine, angle: 90)

    func card(_ x: CGFloat, selected: Bool) {
        let rect = NSRect(x: x, y: 236, width: 322, height: 564)
        let path = NSBezierPath(roundedRect: rect, xRadius: 58, yRadius: 58)
        color(1, 1, 1, selected ? 0.22 : 0.16).setFill()
        path.fill()
        (selected ? color(0.55, 0.90, 1) : color(1, 1, 1, 0.5)).setStroke()
        path.lineWidth = selected ? 20 : 12
        path.stroke()

        color(1, 1, 1, 0.52).setStroke()
        let separator = NSBezierPath()
        separator.move(to: NSPoint(x: x + 5, y: 672))
        separator.line(to: NSPoint(x: x + 317, y: 672))
        separator.lineWidth = 12
        separator.stroke()

        color(1, 1, 1, 0.8).setFill()
        for offset in [52, 100, 148] {
            NSBezierPath(ovalIn: NSRect(x: x + CGFloat(offset) - 16, y: 718, width: 32, height: 32)).fill()
        }

        let points = [
            NSPoint(x: x + 52, y: 362),
            NSPoint(x: x + 120, y: 462),
            NSPoint(x: x + 182, y: 412),
            NSPoint(x: x + 268, y: 572)
        ]
        let line = NSBezierPath()
        line.move(to: points[0])
        for point in points.dropFirst() { line.line(to: point) }
        line.lineCapStyle = .round
        line.lineJoinStyle = .round
        line.lineWidth = 24
        (selected ? color(0.72, 0.96, 1) : color(1, 1, 1, 0.72)).setStroke()
        line.stroke()
        for point in points {
            NSBezierPath(ovalIn: NSRect(x: point.x - 19, y: point.y - 19, width: 38, height: 38)).fill()
        }
    }

    card(146, selected: false)
    card(556, selected: true)
    NSGraphicsContext.restoreGraphicsState()

    guard let data = bitmap.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "CompareTestResultsIcon", code: 2)
    }
    try data.write(to: url)
}

let images: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, size) in images {
    try autoreleasepool {
        try drawIcon(pixelSize: size, to: output.appendingPathComponent(name))
    }
}
