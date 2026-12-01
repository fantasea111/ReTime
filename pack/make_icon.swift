import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

private let rgb = CGColorSpace(name: CGColorSpace.sRGB)!

private func rgbColor(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> CGColor {
    CGColor(colorSpace: rgb, components: [red, green, blue, 1])!
}

// The crest and trough form the waterline of the clock itself. All three
// strokes share the same geometry in the app icon and menu-bar template.
private func drawMark(in context: CGContext, box: CGRect, ink: CGColor, small: Bool) {
    context.saveGState()
    defer { context.restoreGState() }
    context.translateBy(x: box.minX, y: box.minY)
    context.scaleBy(x: box.width / 100, y: box.height / 100)
    context.setStrokeColor(ink)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.setLineWidth(small ? 7.4 : 5.6)
    context.strokeEllipse(in: CGRect(x: 10, y: 10, width: 80, height: 80))

    context.setLineWidth(small ? 6.7 : 5.2)
    context.move(to: CGPoint(x: 12.6, y: 35.8))
    context.addCurve(to: CGPoint(x: 49.5, y: 35.8),
                     control1: CGPoint(x: 26.0, y: 44.4), control2: CGPoint(x: 35.8, y: 44.9))
    context.addCurve(to: CGPoint(x: 87.4, y: 35.8),
                     control1: CGPoint(x: 63.0, y: 26.9), control2: CGPoint(x: 73.7, y: 26.9))
    context.strokePath()

    context.setLineWidth(small ? 7.8 : 6.3)
    context.move(to: CGPoint(x: 49.0, y: 74.2))
    context.addLine(to: CGPoint(x: 49.0, y: 52.8))
    context.addLine(to: CGPoint(x: 63.2, y: 61.2))
    context.strokePath()
}

private func renderIcon(pixels: Int) throws -> CGImage {
    guard let context = CGContext(data: nil, width: pixels, height: pixels,
                                  bitsPerComponent: 8, bytesPerRow: pixels * 4, space: rgb,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { throw CocoaError(.coderInvalidValue) }
    let size = CGFloat(pixels)
    context.scaleBy(x: size / 1024, y: size / 1024)
    let tile = CGRect(x: 84, y: 84, width: 856, height: 856)
    let tilePath = CGPath(roundedRect: tile, cornerWidth: 190, cornerHeight: 190, transform: nil)
    context.addPath(tilePath)
    context.setFillColor(rgbColor(0.862, 0.929, 0.949))
    context.fillPath()

    // At 16 and 32 px use more of the tile and a heavier optical master.
    let compact = pixels <= 32
    let side: CGFloat = compact ? 750 : 709
    let mark = CGRect(x: (1024 - side) / 2, y: (1024 - side) / 2, width: side, height: side)
    drawMark(in: context, box: mark, ink: rgbColor(0.087, 0.216, 0.282), small: compact)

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
    drawMark(in: context, box: page, ink: rgbColor(0, 0, 0), small: true)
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
