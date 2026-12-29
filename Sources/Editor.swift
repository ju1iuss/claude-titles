import AppKit

/// Small box below the title: text, colour, size, one more tag, remove.
final class Editor: NSPanel, NSTextFieldDelegate {
  private let field = NSTextField()
  private let slider = NSSlider(value: 40, minValue: 16, maxValue: 120, target: nil, action: nil)
  private var outside: Any?
  private var change: ((inout Titel) -> Void) -> Void = { _ in }
  private var index = 0

  init() {
    super.init(contentRect: NSRect(x: 0, y: 0, width: 292, height: 163), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    isReleasedWhenClosed = false
    hidesOnDeactivate = false
    level = .popUpMenu
    isOpaque = false
    backgroundColor = .clear
    collectionBehavior = [.fullScreenAuxiliary, .ignoresCycle]
    appearance = NSAppearance(named: .darkAqua)

    let back = NSView()
    back.wantsLayer = true
    back.layer?.backgroundColor = NSColor(hex: "#1C1C1C").cgColor
    back.layer?.cornerRadius = 12
    back.layer?.borderWidth = 1
    back.layer?.borderColor = NSColor(white: 1, alpha: 0.12).cgColor
    contentView = back

    field.placeholderString = "Title"
    field.font = .systemFont(ofSize: 15, weight: .semibold)
    field.bezelStyle = .roundedBezel
    field.delegate = self
    let dots = colors.enumerated().map { i, color in
      let dot = NSButton(title: "", target: self, action: #selector(pick))
      dot.tag = i
      dot.isBordered = false
      dot.wantsLayer = true
      dot.layer?.backgroundColor = NSColor(hex: color.hex).cgColor
      dot.layer?.cornerRadius = 10
      dot.layer?.borderWidth = 1
      dot.layer?.borderColor = NSColor(white: 1, alpha: 0.25).cgColor
      dot.toolTip = color.name
      dot.setAccessibilityLabel(color.name)
      dot.widthAnchor.constraint(equalToConstant: 20).isActive = true
      dot.heightAnchor.constraint(equalToConstant: 20).isActive = true
      return dot
    }
    let rows = [dots.prefix(10), dots.suffix(10)].map { NSStackView(views: Array($0)) }
    rows.forEach { $0.distribution = .equalSpacing }
    slider.target = self
    slider.action = #selector(resize)
    slider.setAccessibilityLabel("Font size")
    let more = NSButton(title: "Add tag", target: self, action: #selector(add))
    let gone = NSButton(title: "Remove", target: self, action: #selector(remove))
    let buttons = NSStackView(views: [more, NSView(), gone])
    let all = NSStackView(views: [field] + rows + [slider, buttons])
    all.orientation = .vertical
    all.spacing = 9
    all.translatesAutoresizingMaskIntoConstraints = false
    back.addSubview(all)
    for row in [field, slider, buttons] + rows { row.widthAnchor.constraint(equalTo: all.widthAnchor).isActive = true }
    NSLayoutConstraint.activate([
      all.leadingAnchor.constraint(equalTo: back.leadingAnchor, constant: 12),
      all.trailingAnchor.constraint(equalTo: back.trailingAnchor, constant: -12),
      all.topAnchor.constraint(equalTo: back.topAnchor, constant: 12),
      all.bottomAnchor.constraint(equalTo: back.bottomAnchor, constant: -10),
    ])
  }

  override var canBecomeKey: Bool { true }

  func show(_ titel: Titel, index: Int, under box: NSRect, change: @escaping ((inout Titel) -> Void) -> Void) {
    self.index = index
    self.change = change
    field.stringValue = titel.tags[index].text
    slider.doubleValue = titel.size
    contentView?.layoutSubtreeIfNeeded()
    let screen = NSScreen.screens.first { $0.frame.intersects(box) }?.visibleFrame ?? box
    let x = min(max(box.minX, screen.minX + 8), screen.maxX - frame.width - 8)
    setFrameOrigin(NSPoint(x: x, y: max(screen.minY + 8, box.minY - frame.height - 6)))
    makeKeyAndOrderFront(nil)
    makeFirstResponder(field)
    if outside == nil {
      outside = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in self?.done() }
    }
  }

  func done() {
    guard isVisible else { return }
    if let outside { NSEvent.removeMonitor(outside) }
    outside = nil
    orderOut(nil)
    change { $0.tags.removeAll { $0.text.trimmingCharacters(in: .whitespaces).isEmpty } }
  }

  override func cancelOperation(_ sender: Any?) { done() }

  func controlTextDidChange(_ note: Notification) {
    let text = String(field.stringValue.prefix(60))
    change { [index] in if $0.tags.indices.contains(index) { $0.tags[index].text = text } }
  }

  func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
    guard [#selector(insertNewline), #selector(cancelOperation)].contains(selector) else { return false }
    done()
    return true
  }

  @objc private func pick(_ dot: NSButton) {
    change { [index] in if $0.tags.indices.contains(index) { $0.tags[index].color = colors[dot.tag].hex } }
  }

  @objc private func resize() {
    let size = slider.doubleValue.rounded()
    change { $0.size = size }
  }

  @objc private func add() {
    change { titel in
      titel.tags.append(Tag(text: "New", color: colors[titel.tags.count % 8].hex))
      self.index = titel.tags.count - 1
    }
    field.stringValue = "New"
    makeFirstResponder(field)
  }

  @objc private func remove() {
    change { [index] in if $0.tags.indices.contains(index) { $0.tags.remove(at: index) } }
    done()
  }
}
