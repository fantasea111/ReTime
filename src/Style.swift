import AppKit
import SwiftUI

enum Ink {
  static let paper = Color(white: 0.965)
  static let text = Color(white: 0.13)
  static let muted = Color(white: 0.22)
  static let line = Color.black.opacity(0.15)

  static func foreground(opacity: Double, secondary: Bool) -> Color {
    let blend = min(1, max(0, (opacity - 0.5) / 0.33))
    return Color(white: secondary ? 0.036 + 0.17 * blend : 0.014 + 0.11 * blend)
  }
}

@MainActor
enum ReTimeBrand {
  static let mark: NSImage = {
    let size = NSSize(width: 18, height: 18)
    let bundled = Bundle.main.url(forResource: "ReTimeMark", withExtension: "pdf")
      .flatMap { NSImage(contentsOf: $0) }
    let image = bundled ?? NSImage(size: size, flipped: false) { _ in
      NSColor.black.setStroke()
      let face = NSBezierPath(ovalIn: NSRect(x: 1.5, y: 1.5, width: 15, height: 15))
      face.lineWidth = 1.6
      face.stroke()
      let hands = NSBezierPath()
      hands.lineWidth = 1.6
      hands.lineCapStyle = .round
      hands.lineJoinStyle = .round
      hands.move(to: NSPoint(x: 9, y: 14))
      hands.line(to: NSPoint(x: 9, y: 9))
      hands.line(to: NSPoint(x: 12, y: 7.5))
      hands.stroke()
      return true
    }
    image.size = size
    image.isTemplate = true
    image.accessibilityDescription = "ReTime"
    return image
  }()
}

struct DialMark: View {
  var body: some View {
    Image(nsImage: ReTimeBrand.mark)
      .renderingMode(.template)
      .resizable().aspectRatio(contentMode: .fit)
      .frame(width: 18, height: 18)
      .accessibilityHidden(true)
  }
}

extension WindowPlacement {
  var title: String {
    switch self {
    case .top: return "置顶"
    case .normal: return "普通"
    case .bottom: return "置底"
    }
  }

  var symbol: String {
    switch self {
    case .top: return "square.3.layers.3d.top.filled"
    case .normal: return "square.3.layers.3d"
    case .bottom: return "square.3.layers.3d.bottom.filled"
    }
  }
}

struct ToolIcon: View {
  var symbol: String
  var label: String
  var color: Color = Ink.muted
  var action: () -> Void
  @State private var over = false
  var body: some View {
    Button(action: action) {
      Image(systemName: symbol).font(.system(size: 13, weight: .medium))
        .frame(width: 28, height: 28).background(over ? Ink.text.opacity(0.1) : .clear)
        .clipShape(RoundedRectangle(cornerRadius: 7)).contentShape(Rectangle())
    }.buttonStyle(.plain).foregroundStyle(color).help(label).accessibilityLabel(label)
      .onHover { over = $0 }
  }
}

struct CheckButton: View {
  var done: Bool
  var label: String
  var action: () -> Void
  @State private var over = false

  var body: some View {
    Button(action: action) {
      Image(systemName: done || over ? "checkmark.circle" : "circle")
        .font(.system(size: 17, weight: .regular))
        .frame(width: 30, height: 32).contentShape(Rectangle())
    }.buttonStyle(.plain).help(label).accessibilityLabel(label).onHover { over = $0 }
  }
}
