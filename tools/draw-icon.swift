import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Render the Finder icon at all macOS iconset sizes from one drawing.
func render(size: Int) -> CGImage {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                            bytesPerRow: 0, space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let scale = CGFloat(size) / 1024
    context.scaleBy(x: scale, y: scale)

    func color(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
    func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
                 _ radius: CGFloat) -> CGPath {
        CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h),
               cornerWidth: radius, cornerHeight: radius, transform: nil)
    }
    func fill(_ path: CGPath, _ color: CGColor) {
        context.addPath(path)
        context.setFillColor(color)
        context.fillPath()
    }

    // Tinted tile, then the trackpad and three points of contact.
    let tile = rounded(100, 100, 824, 824, 182)
    fill(rounded(100, 80, 824, 824, 182), color(0x0C1529, alpha: 0.34))
    fill(tile, color(0x264984))

    context.saveGState()
    context.addPath(tile)
    context.clip()
    let shade = CGMutablePath()
    shade.move(to: CGPoint(x: 95, y: 344))
    shade.addQuadCurve(to: CGPoint(x: 930, y: 555), control: CGPoint(x: 610, y: 396))
    shade.addLine(to: CGPoint(x: 930, y: 95))
    shade.addLine(to: CGPoint(x: 95, y: 95))
    shade.closeSubpath()
    fill(shade, color(0x1D3766))
    context.addPath(rounded(107, 107, 810, 810, 175))
    context.setLineWidth(14)
    context.setStrokeColor(color(0xC2DCFF, alpha: 0.25))
    context.strokePath()
    context.restoreGState()

    fill(rounded(234, 260, 556, 504, 112), color(0xE4EFFF))
    fill(rounded(271, 297, 482, 430, 75), color(0x1A315D))
    for x: CGFloat in [372, 652] {
        context.setFillColor(color(0xD9E8FF))
        context.fillEllipse(in: CGRect(x: x - 44, y: 512, width: 88, height: 88))
    }
    context.setFillColor(color(0x72F2CF))
    context.fillEllipse(in: CGRect(x: 454, y: 498, width: 116, height: 116))
    fill(rounded(445, 372, 134, 27, 13.5), color(0x91B3EC))
    return context.makeImage()!
}

let args = CommandLine.arguments
guard args.count == 2 else {
    FileHandle.standardError.write(Data("Usage: swift tools/draw-icon.swift OUTPUT.iconset\n".utf8))
    exit(2)
}
let output = URL(fileURLWithPath: args[1], isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for factor in [1, 2] {
        let suffix = factor == 2 ? "@2x" : ""
        let file = output.appendingPathComponent("icon_\(base)x\(base)\(suffix).png")
        let dest = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString,
                                                   1, nil)!
        CGImageDestinationAddImage(dest, render(size: base * factor), nil)
        guard CGImageDestinationFinalize(dest) else {
            FileHandle.standardError.write(Data("Could not write \(file.path)\n".utf8))
            exit(1)
        }
    }
}
