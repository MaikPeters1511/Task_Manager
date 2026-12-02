import AppKit
import Foundation

let rootDir = FileManager.default.currentDirectoryPath
let sourcePath = "\(rootDir)/Assets/hero_artwork.jpg"
let icnsOutPath = "\(rootDir)/Assets/AppIcon.icns"
let appLogoOutPath = "\(rootDir)/Assets/AppLogo.png"

guard let sourceImage = NSImage(contentsOfFile: sourcePath),
      let tiffData = sourceImage.tiffRepresentation,
      let sourceBitmap = NSBitmapImageRep(data: tiffData),
      let cgSource = sourceBitmap.cgImage
else {
    fputs("Failed to load source artwork at \(sourcePath)\n", stderr)
    exit(1)
}

let srcW = CGFloat(cgSource.width)
let srcH = CGFloat(cgSource.height)
let cropInsetX = srcW * 0.116
let cropInsetY = srcH * 0.116
let cropRect = CGRect(
    x: cropInsetX,
    y: cropInsetY,
    width: srcW - cropInsetX * 2,
    height: srcH - cropInsetY * 2
)

guard let croppedCG = cgSource.cropping(to: cropRect) else {
    fputs("Failed to crop source artwork\n", stderr)
    exit(1)
}

func renderIconPNG(pixelSize: Int, includeMacOSDockMargin: Bool) -> Data? {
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
    ) else { return nil }

    bitmap.size = NSSize(width: pixelSize, height: pixelSize)

    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    guard let ctx = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }
    ctx.imageInterpolation = .high
    NSGraphicsContext.current = ctx

    let s = CGFloat(pixelSize)
    let margin = includeMacOSDockMargin ? (s * 0.094) : (s * 0.02)
    let targetRect = NSRect(x: margin, y: margin, width: s - margin * 2, height: s - margin * 2)
    let cornerRadius = targetRect.width * 0.225

    if pixelSize >= 64 {
        NSGraphicsContext.current?.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowOffset = NSSize(width: 0, height: -s * 0.018)
        shadow.shadowBlurRadius = s * 0.045
        shadow.shadowColor = NSColor(calibratedWhite: 0.0, alpha: 0.48)
        shadow.set()

        let shadowPath = NSBezierPath(roundedRect: targetRect, xRadius: cornerRadius, yRadius: cornerRadius)
        NSColor(calibratedRed: 0.05, green: 0.11, blue: 0.20, alpha: 1.0).setFill()
        shadowPath.fill()
        NSGraphicsContext.current?.restoreGraphicsState()
    }

    let clipPath = NSBezierPath(roundedRect: targetRect, xRadius: cornerRadius, yRadius: cornerRadius)
    NSGraphicsContext.current?.saveGraphicsState()
    clipPath.addClip()
    ctx.cgContext.draw(croppedCG, in: targetRect)
    NSGraphicsContext.current?.restoreGraphicsState()

    let rimPath = NSBezierPath(
        roundedRect: targetRect.insetBy(dx: max(0.5, s * 0.004), dy: max(0.5, s * 0.004)),
        xRadius: cornerRadius,
        yRadius: cornerRadius
    )
    NSColor(calibratedRed: 0.38, green: 0.82, blue: 1.0, alpha: 0.35).setStroke()
    rimPath.lineWidth = max(1.0, s * 0.008)
    rimPath.stroke()

    return bitmap.representation(using: .png, properties: [:])
}

func appendUInt32BE(_ value: UInt32, to data: inout Data) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

// Standard Apple ICNS PNG chunk types (16px up to 1024px Retina)
let icnsEntries: [(String, Int)] = [
    ("icp4", 16),
    ("ic11", 32),
    ("icp5", 32),
    ("ic12", 64),
    ("ic07", 128),
    ("ic13", 256),
    ("ic08", 256),
    ("ic14", 512),
    ("ic09", 512),
    ("ic10", 1024)
]

var chunksData = Data()
for (osType, px) in icnsEntries {
    guard let png = renderIconPNG(pixelSize: px, includeMacOSDockMargin: true) else { continue }
    chunksData.append(contentsOf: osType.utf8)
    appendUInt32BE(UInt32(8 + png.count), to: &chunksData)
    chunksData.append(png)
}

var icnsFile = Data()
icnsFile.append(contentsOf: "icns".utf8)
appendUInt32BE(UInt32(8 + chunksData.count), to: &icnsFile)
icnsFile.append(chunksData)

try icnsFile.write(to: URL(fileURLWithPath: icnsOutPath))

if let logoData = renderIconPNG(pixelSize: 512, includeMacOSDockMargin: false) {
    try logoData.write(to: URL(fileURLWithPath: appLogoOutPath))
}
