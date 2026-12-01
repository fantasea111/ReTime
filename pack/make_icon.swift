import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

private let rgb = CGColorSpace(name: CGColorSpace.sRGB)!

private func color(_ hex: UInt32) -> CGColor {
    let components = [CGFloat((hex >> 16) & 255) / 255, CGFloat((hex >> 8) & 255) / 255,
                      CGFloat(hex & 255) / 255, 1]
    return CGColor(colorSpace: rgb, components: components)!
}

// Both banks use this contour in a 128-point, top-left-origin drawing.
// Their half-turn symmetry defines the hourglass. The gap is the watercourse.
private let upperBank: CGPath = {
    let bank = CGMutablePath()
    bank.move(to: CGPoint(x: 32.3, y: 29))
    bank.addLine(to: CGPoint(x: 95.7, y: 29))
    bank.addQuadCurve(to: CGPoint(x: 97.2, y: 31), control: CGPoint(x: 97.7, y: 29))
    bank.addCurve(to: CGPoint(x: 68, y: 57.4),
                  control1: CGPoint(x: 94.7, y: 43.7), control2: CGPoint(x: 80.8, y: 51.8))
    bank.addCurve(to: CGPoint(x: 41.2, y: 78),
                  control1: CGPoint(x: 55.2, y: 63), control2: CGPoint(x: 46.5, y: 69))
    bank.addCurve(to: CGPoint(x: 49.2, y: 54.8),
                  control1: CGPoint(x: 42.5, y: 67.6), control2: CGPoint(x: 50.4, y: 61.6))
    bank.addCurve(to: CGPoint(x: 30.9, y: 31.2),
                  control1: CGPoint(x: 48, y: 48), control2: CGPoint(x: 35.2, y: 44))
    bank.addQuadCurve(to: CGPoint(x: 32.3, y: 29), control: CGPoint(x: 30, y: 29))
    bank.closeSubpath()
    return bank
}()

private let tileGradient = CGGradient(colorsSpace: rgb,
    colors: [color(0x416CE3), color(0x2847B7), color(0x202C79)] as CFArray,
    locations: [0, 0.51, 1])!
private let lowerGradient = CGGradient(colorsSpace: rgb,
    colors: [color(0x83DDF7), color(0xDDF3FF)] as CFArray, locations: [0, 1])!

private func drawBanks(in context: CGContext, gap: CGFloat, monochrome: Bool) {
    context.saveGState()
    context.translateBy(x: 0, y: -gap)
    context.setFillColor(monochrome ? color(0) : color(0xF8FBFF))
    context.addPath(upperBank)
    context.fillPath()
    context.restoreGState()

    var halfTurn = CGAffineTransform(a: -1, b: 0, c: 0, d: -1, tx: 128, ty: 128 + gap)
    context.saveGState()
    context.addPath(upperBank.copy(using: &halfTurn)!)
    if monochrome {
        context.setFillColor(color(0))
        context.fillPath()
    } else {
        context.clip()
        context.drawLinearGradient(lowerGradient, start: CGPoint(x: 62, y: 58),
                                   end: CGPoint(x: 84, y: 99),
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    context.restoreGState()
}

private func renderIcon(pixels: Int) throws -> CGImage {
    guard let context = CGContext(data: nil, width: pixels, height: pixels,
                                  bitsPerComponent: 8, bytesPerRow: pixels * 4, space: rgb,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { throw CocoaError(.coderInvalidValue) }
    let side = CGFloat(pixels)
    context.translateBy(x: 0, y: side)
    context.scaleBy(x: side / 128, y: -side / 128)

    context.saveGState()
    let tile = CGPath(roundedRect: CGRect(x: 9, y: 9, width: 110, height: 110),
                      cornerWidth: 25, cornerHeight: 25, transform: nil)
    context.addPath(tile)
    context.clip()
    context.drawLinearGradient(tileGradient, start: CGPoint(x: 22, y: 15),
                               end: CGPoint(x: 103, y: 119),
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    context.restoreGState()

    // Small Dock/Finder sizes get a larger mark and a wider central channel.
    let compact = pixels <= 32
    if compact {
        context.translateBy(x: 64, y: 64)
        context.scaleBy(x: 1.1, y: 1.1)
        context.translateBy(x: -64, y: -64)
    }
    drawBanks(in: context, gap: compact ? 1.6 : 0, monochrome: false)
    guard let image = context.makeImage() else { throw CocoaError(.fileWriteUnknown) }
    return image
}

private func png(_ image: CGImage) throws -> Data {
    let data = NSMutableData()
    guard let writer = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
    else { throw CocoaError(.fileWriteUnknown) }
    CGImageDestinationAddImage(writer, image, nil)
    guard CGImageDestinationFinalize(writer) else { throw CocoaError(.fileWriteUnknown) }
    return data as Data
}

private func renderTemplate() throws -> Data {
    let data = NSMutableData()
    var page = CGRect(x: 0, y: 0, width: 18, height: 18)
    guard let consumer = CGDataConsumer(data: data),
          let context = CGContext(consumer: consumer, mediaBox: &page, nil)
    else { throw CocoaError(.fileWriteUnknown) }
    context.beginPDFPage(nil)
    // Use the full menu-bar height. Preserve the channel as transparent paper
    // so the same vector works over both light and dark system appearances.
    context.translateBy(x: 9, y: 9)
    context.scaleBy(x: 0.213, y: -0.213)
    context.translateBy(x: -64, y: -64)
    drawBanks(in: context, gap: 1.3, monochrome: true)
    context.endPDFPage()
    context.closePDF()
    return data as Data
}

private func block(_ type: String, _ payload: Data) -> Data {
    var result = Data(type.utf8)
    var size = UInt32(payload.count + 8).bigEndian
    withUnsafeBytes(of: &size) { result.append(contentsOf: $0) }
    result.append(payload)
    return result
}

// macOS stores the 16- and 32-pixel, non-Retina families as planar ARGB.
// Each literal packet carries up to 128 bytes of one unpremultiplied channel.
private func smallIcon(_ image: CGImage) throws -> Data {
    guard let pixels = image.dataProvider?.data,
          let bytes = CFDataGetBytePtr(pixels) else { throw CocoaError(.fileReadUnknown) }
    var payload = Data("ARGB".utf8)
    for channel in [3, 0, 1, 2] {
        var plane = [UInt8]()
        for y in 0..<image.height {
            for x in 0..<image.width {
                let offset = y * image.bytesPerRow + 4 * x
                let alpha = Int(bytes[offset + 3])
                let value = Int(bytes[offset + channel])
                if channel == 3 || alpha == 0 {
                    plane.append(UInt8(value))
                } else {
                    plane.append(UInt8(clamping: (value * 255 + alpha / 2) / alpha))
                }
            }
        }
        for start in stride(from: 0, to: plane.count, by: 128) {
            let end = min(start + 128, plane.count)
            payload.append(UInt8(end - start - 1))
            payload.append(contentsOf: plane[start..<end])
        }
    }
    return payload
}

guard CommandLine.arguments.count == 2 else {
    fputs("Usage: swift pack/make_icon.swift <output-directory>\n", stderr)
    exit(2)
}
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let sizes = [(16, "ic04", "ic11"), (32, "ic05", "ic12"), (128, "ic07", "ic13"),
             (256, "ic08", "ic14"), (512, "ic09", "ic10")]
var entries = Data()
for (points, standard, retina) in sizes {
    let standardImage = try renderIcon(pixels: points)
    let payload = try points <= 32 ? smallIcon(standardImage) : png(standardImage)
    entries.append(block(standard, payload))
    entries.append(block(retina, try png(renderIcon(pixels: points * 2))))
}
try block("icns", entries).write(to: output.appendingPathComponent("Shisu.icns"), options: .atomic)
try renderTemplate().write(to: output.appendingPathComponent("ShisuMark.pdf"), options: .atomic)
try png(renderIcon(pixels: 1024)).write(to: output.appendingPathComponent("Icon-1024.png"), options: .atomic)
