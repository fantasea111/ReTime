import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

private let rgb = CGColorSpace(name: CGColorSpace.sRGB)!

private let paper = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
private let ink = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)

// Original 256-point paths shared by the app icon, editable SVG and menu template.
private let dialAndWave: CGPath = {
    let path = CGMutablePath()
    path.move(to: CGPoint(x: 177, y: 74))
    path.addCurve(to: CGPoint(x: 127, y: 54), control1: CGPoint(x: 164, y: 61), control2: CGPoint(x: 146, y: 54))
    path.addCurve(to: CGPoint(x: 54, y: 128), control1: CGPoint(x: 86, y: 54), control2: CGPoint(x: 54, y: 87))
    path.addCurve(to: CGPoint(x: 128, y: 202), control1: CGPoint(x: 54, y: 170), control2: CGPoint(x: 87, y: 202))
    path.addCurve(to: CGPoint(x: 202, y: 128), control1: CGPoint(x: 169, y: 202), control2: CGPoint(x: 202, y: 169))
    path.addCurve(to: CGPoint(x: 198, y: 106), control1: CGPoint(x: 202, y: 119), control2: CGPoint(x: 200, y: 111))
    path.addCurve(to: CGPoint(x: 157, y: 148), control1: CGPoint(x: 196, y: 132), control2: CGPoint(x: 178, y: 148))
    path.addCurve(to: CGPoint(x: 113, y: 132), control1: CGPoint(x: 140, y: 148), control2: CGPoint(x: 127, y: 141))
    path.addCurve(to: CGPoint(x: 82, y: 126), control1: CGPoint(x: 101, y: 124), control2: CGPoint(x: 91, y: 122))
    path.addCurve(to: CGPoint(x: 67, y: 141), control1: CGPoint(x: 75, y: 129), control2: CGPoint(x: 70, y: 134))
    path.addCurve(to: CGPoint(x: 66, y: 128), control1: CGPoint(x: 66, y: 137), control2: CGPoint(x: 66, y: 132))
    path.addCurve(to: CGPoint(x: 129, y: 65), control1: CGPoint(x: 66, y: 92), control2: CGPoint(x: 94, y: 65))
    path.addCurve(to: CGPoint(x: 177, y: 74), control1: CGPoint(x: 147, y: 65), control2: CGPoint(x: 162, y: 69))
    path.closeSubpath()
    path.move(to: CGPoint(x: 72, y: 154))
    path.addCurve(to: CGPoint(x: 110, y: 145), control1: CGPoint(x: 80, y: 139), control2: CGPoint(x: 95, y: 136))
    path.addCurve(to: CGPoint(x: 154, y: 165), control1: CGPoint(x: 125, y: 154), control2: CGPoint(x: 136, y: 164))
    path.addCurve(to: CGPoint(x: 183, y: 158), control1: CGPoint(x: 164, y: 166), control2: CGPoint(x: 175, y: 163))
    path.addCurve(to: CGPoint(x: 128, y: 189), control1: CGPoint(x: 170, y: 178), control2: CGPoint(x: 150, y: 189))
    path.addCurve(to: CGPoint(x: 72, y: 154), control1: CGPoint(x: 104, y: 189), control2: CGPoint(x: 82, y: 176))
    path.closeSubpath()
    return path
}()

private let needle: CGPath = {
    let path = CGMutablePath()
    path.move(to: CGPoint(x: 111, y: 127))
    path.addCurve(to: CGPoint(x: 141, y: 105), control1: CGPoint(x: 119, y: 121), control2: CGPoint(x: 129, y: 114))
    path.addCurve(to: CGPoint(x: 184, y: 79), control1: CGPoint(x: 155, y: 95), control2: CGPoint(x: 166, y: 87))
    path.addCurve(to: CGPoint(x: 151, y: 116), control1: CGPoint(x: 173, y: 93), control2: CGPoint(x: 163, y: 105))
    path.addCurve(to: CGPoint(x: 128, y: 136), control1: CGPoint(x: 143, y: 124), control2: CGPoint(x: 135, y: 131))
    path.addCurve(to: CGPoint(x: 111, y: 127), control1: CGPoint(x: 122, y: 134), control2: CGPoint(x: 117, y: 130))
    path.closeSubpath()
    return path
}()

private func drawMark(in context: CGContext, compact: Bool) {
    context.setFillColor(ink)
    context.addPath(dialAndWave)
    if compact {
        // Keep the outer sweep continuous at 1x without closing the wave trough.
        context.setStrokeColor(ink)
        context.setLineWidth(1.4)
        context.setLineJoin(.round)
        context.drawPath(using: .eoFillStroke)
    } else {
        context.fillPath(using: .evenOdd)
    }

    context.saveGState()
    if compact {
        // Give the needle air above the wave and inset its tip from the dial.
        context.translateBy(x: 147, y: 104)
        context.scaleBy(x: 0.90, y: 0.90)
        context.translateBy(x: -147, y: -108)
    }
    context.addPath(needle)
    context.fillPath()
    context.restoreGState()
}

private func renderIcon(pixels: Int) throws -> CGImage {
    guard let context = CGContext(data: nil, width: pixels, height: pixels,
                                  bitsPerComponent: 8, bytesPerRow: pixels * 4, space: rgb,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { throw CocoaError(.coderInvalidValue) }
    let side = CGFloat(pixels)
    context.translateBy(x: 0, y: side)
    context.scaleBy(x: side / 256, y: -side / 256)
    let tile = CGPath(roundedRect: CGRect(x: 20, y: 20, width: 216, height: 216),
                      cornerWidth: 49, cornerHeight: 49, transform: nil)
    context.setFillColor(paper)
    context.addPath(tile)
    context.fillPath()

    let compact = pixels <= 32
    if compact {
        context.translateBy(x: 128, y: 128)
        context.scaleBy(x: 1.10, y: 1.10)
        context.translateBy(x: -128, y: -128)
    }
    drawMark(in: context, compact: compact)
    guard let image = context.makeImage() else { throw CocoaError(.fileWriteUnknown) }
    return image
}

// These master paths use integer control points and only M, C and Z commands.
private func svgPath(_ path: CGPath) -> String {
    var commands: [String] = []
    path.applyWithBlock { element in
        let points = element.pointee.points
        func pair(_ index: Int) -> String {
            "\(Int(points[index].x)) \(Int(points[index].y))"
        }
        switch element.pointee.type {
        case .moveToPoint: commands.append("M" + pair(0))
        case .addCurveToPoint: commands.append("C" + [pair(0), pair(1), pair(2)].joined(separator: " "))
        case .closeSubpath: commands.append("Z")
        default: preconditionFailure("Unsupported master contour")
        }
    }
    return commands.joined(separator: " ")
}

private func renderSVG() -> String {
    """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="1024" height="1024" role="img" aria-labelledby="name">
      <title id="name">ReTime · 白底黑色环流图标</title>
      <rect x="20" y="20" width="216" height="216" rx="49" fill="#fff"/>
      <path fill="#000" fill-rule="evenodd" d="\(svgPath(dialAndWave))"/>
      <path fill="#000" d="\(svgPath(needle))"/>
    </svg>
    """ + "\n"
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
    // Only the mark is painted in this PDF. AppKit tints its alpha for the menu bar.
    context.translateBy(x: 9, y: 9)
    context.scaleBy(x: 0.102, y: -0.102)
    context.translateBy(x: -128, y: -128)
    drawMark(in: context, compact: true)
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
try block("icns", entries).write(to: output.appendingPathComponent("ReTime.icns"), options: .atomic)
try renderTemplate().write(to: output.appendingPathComponent("ReTimeMark.pdf"), options: .atomic)
try png(renderIcon(pixels: 1024)).write(to: output.appendingPathComponent("Icon-1024.png"), options: .atomic)
try renderSVG().write(to: output.appendingPathComponent("Icon.svg"), atomically: true, encoding: .utf8)
