import AppKit

/// Draws the tags side by side. Drag to move, click to edit.
final class TagView: NSView {
  var tags: [Tag] = [] { didSet { needsDisplay = true } }
  var size = 40.0 { didSet { needsDisplay = true } }
  var onDrag: (CGSize, Bool) -> Void = { _, _ in }
  var onClick: (Int) -> Void = { _ in }
  private var press: NSPoint?
  private var isDragging = false

  private static func text(_ tag: Tag, _ size: Double) -> NSAttributedString {
    let text = tag.text.uppercased().precomposedStringWithCanonicalMapping
    let ink = NSColor(hex: tag.color).ink
    let line = NSMutableAttributedString()
    for (char, weight) in zip(text, weightsFor(text)) {
      let font = rounded(size, weight)
      line.append(NSAttributedString(string: String(char), attributes: [.font: font, .foregroundColor: ink, .kern: -0.05 * size]))
    }
    return line
  }

  /// Apple's rounded system font, so nothing has to be bundled.
  private static func rounded(_ size: Double, _ weight: Int) -> NSFont {
    let font = NSFont.systemFont(ofSize: size, weight: weights[weight])
    return font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? font
  }

  static func boxes(_ tags: [Tag], _ size: Double) -> [NSRect] {
    var x = 0.0
    return tags.map { tag in
      let width = ceil(text(tag, size).size().width + 0.69 * size)
      defer { x += width + 0.14 * size }
      return NSRect(x: x, y: 0, width: width, height: ceil(1.24 * size))
    }
  }

  /// Shrinks the font until the title fits the window.
  static func fit(_ tags: [Tag], _ size: Double, width: Double) -> (size: Double, box: NSSize) {
    let full = boxes(tags, size).last?.maxX ?? 0
    let size = full > width ? floor(size * width / full) : size
    let last = boxes(tags, size).last ?? .zero
    return (size, NSSize(width: last.maxX, height: last.height))
  }

  override func draw(_ dirtyRect: NSRect) {
    for (tag, box) in zip(tags, Self.boxes(tags, size)) {
      NSColor(hex: tag.color).setFill()
      NSBezierPath(roundedRect: box, xRadius: 0.2 * size, yRadius: 0.2 * size).fill()
      let line = CTLineCreateWithAttributedString(Self.text(tag, size))
      let context = NSGraphicsContext.current!.cgContext
      context.textPosition = CGPoint(x: box.minX + 0.32 * size, y: (box.height - Self.rounded(size, 1).capHeight) / 2)
      CTLineDraw(line, context)
    }
  }

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }

  override func mouseDown(with event: NSEvent) {
    press = window?.convertPoint(toScreen: event.locationInWindow)
    isDragging = false
  }

  override func mouseDragged(with event: NSEvent) {
    guard let press, let now = window?.convertPoint(toScreen: event.locationInWindow) else { return }
    let by = CGSize(width: now.x - press.x, height: now.y - press.y)
    guard isDragging || hypot(by.width, by.height) > 3 else { return }
    isDragging = true
    self.press = now
    onDrag(by, false)
  }

  override func mouseUp(with event: NSEvent) {
    if isDragging {
      onDrag(.zero, true)
    } else {
      let x = convert(event.locationInWindow, from: nil).x
      onClick(Self.boxes(tags, size).firstIndex { x <= $0.maxX } ?? max(0, tags.count - 1))
    }
    press = nil
    isDragging = false
  }
}

final class TagPanel: NSPanel {
  let view = TagView()

  init() {
    super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    isFloatingPanel = false
    hidesOnDeactivate = false
    isReleasedWhenClosed = false
    isOpaque = false
    backgroundColor = .clear
    hasShadow = false
    animationBehavior = .none
    collectionBehavior = [.fullScreenAuxiliary, .ignoresCycle]
    contentView = view
  }

  override var canBecomeKey: Bool { false }
  override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}
