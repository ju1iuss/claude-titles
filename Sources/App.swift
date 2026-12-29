import AppKit
import ServiceManagement

struct Win {
  let id: Int
  let pid: Int32
  let layer: Int
  let frame: CGRect // Origin top left, as CGWindowList reports it
}

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
  static let claude = "com.anthropic.claudefordesktop"
  var titles: [Titel] = []
  var panels: [Int: TagPanel] = [:]
  let editor = Editor()
  private var item: NSStatusItem?
  private var timer: Timer?
  private var fastUntil = Date.distantPast
  private var lastFrames: [Int: CGRect] = [:]
  private var nextCleanup = Date.distantPast
  private var dragged: Int?
  private let store = UserDefaults.standard

  // Load early: when /titel launches the app, the command arrives before "didFinish".
  func applicationWillFinishLaunching(_ note: Notification) {
    if let data = store.data(forKey: "titles"), let saved = try? JSONDecoder().decode([Titel].self, from: data) { titles = saved }
  }

  func applicationDidFinishLaunching(_ note: Notification) {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    item.button?.image = NSImage(systemSymbolName: "tag.fill", accessibilityDescription: "Claude Titles")
    item.menu = NSMenu()
    item.menu?.delegate = self
    self.item = item
    for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification] {
      NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.hurry() }
    }
    tick()
  }

  // MARK: Commands

  /// claude-titel://set?args=Edit%20red comes from /titel and applies to the frontmost Claude window.
  func application(_ application: NSApplication, open urls: [URL]) {
    for url in urls where url.host == "set" {
      let args = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "args" }?.value ?? ""
      set(args.trimmingCharacters(in: .whitespacesAndNewlines))
    }
  }

  func set(_ args: String) {
    guard let front = windows().claude.first else { return }
    editor.done()
    let now = titles.first { $0.window == front.id }
    if ["off", "aus"].contains(args.lowercased()) {
      titles.removeAll { $0.window == front.id }
    } else {
      let wanted = parse(args, tags: now?.tags ?? [], size: now?.size ?? defaultSize)
      guard !wanted.tags.isEmpty else { return }
      if now == nil { titles.append(fresh(front)) }
      edit(front.id) { $0.tags = wanted.tags; $0.size = wanted.size }
    }
    save()
    hurry()
  }

  private var defaultSize: Double { store.object(forKey: "size") as? Double ?? 40 }

  private func fresh(_ win: Win) -> Titel {
    // Next to the buttons in the title bar, where no chat name is shown.
    Titel(window: win.id, pid: win.pid, frame: win.frame, tags: [], size: defaultSize,
          right: store.object(forKey: "right") as? Double ?? 124, top: store.object(forKey: "top") as? Double ?? 4)
  }

  private func edit(_ window: Int, _ change: (inout Titel) -> Void) {
    guard let i = titles.firstIndex(where: { $0.window == window }) else { return }
    change(&titles[i])
    store.set(titles[i].size, forKey: "size")
  }

  private func save() {
    titles.removeAll { $0.tags.isEmpty }
    store.set(try? JSONEncoder().encode(titles), forKey: "titles")
  }

  private func openEditor(_ window: Int, _ index: Int) {
    guard let titel = titles.first(where: { $0.window == window }), titel.tags.indices.contains(index), let panel = panels[window] else { return }
    editor.show(titel, index: index, under: panel.frame) { [weak self] change in
      guard let self else { return }
      self.edit(window, change)
      if !self.editor.isVisible { self.save() }
      self.update()
    }
  }

  // MARK: Menu

  func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    menu.addItem(withTitle: "Title for frontmost Claude window", action: #selector(titleFront), keyEquivalent: "").target = self
    let login = menu.addItem(withTitle: "Start at login", action: #selector(toggleLogin), keyEquivalent: "")
    login.target = self
    login.state = SMAppService.mainApp.status == .enabled ? .on : .off
    menu.addItem(.separator())
    menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate), keyEquivalent: "q")
  }

  @objc func titleFront() {
    guard let front = windows().claude.first else { return }
    if !titles.contains(where: { $0.window == front.id }) { set("Title") }
    update()
    openEditor(front.id, 0)
  }

  @objc private func toggleLogin() {
    let service = SMAppService.mainApp
    do { try service.status == .enabled ? service.unregister() : service.register() } catch { NSSound.beep() }
  }

  // MARK: Follow the windows

  private func hurry() {
    fastUntil = Date().addingTimeInterval(0.4)
    tick()
  }

  /// Eight times a second when idle, sixty while a window moves.
  private func tick() {
    timer?.invalidate()
    update()
    let isFast = Date() < fastUntil
    let next = Timer(timeInterval: isFast ? 1.0 / 60 : titles.isEmpty ? 1 : 0.12, repeats: false) { [weak self] _ in self?.tick() }
    next.tolerance = isFast ? 0 : 0.03
    RunLoop.main.add(next, forMode: .common)
    timer = next
  }

  /// Visible windows, frontmost first.
  func windows(all: Bool = false) -> (claude: [Win], order: [Int]) {
    let pids = Set(NSRunningApplication.runningApplications(withBundleIdentifier: Self.claude).map(\.processIdentifier))
    let list = CGWindowListCopyWindowInfo(all ? .optionAll : [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    var claude: [Win] = []
    var order: [Int] = []
    for info in list {
      guard let id = info[kCGWindowNumber as String] as? Int, let pid = info[kCGWindowOwnerPID as String] as? Int32,
            let layer = info[kCGWindowLayer as String] as? Int, let bounds = info[kCGWindowBounds as String] as? NSDictionary,
            let frame = CGRect(dictionaryRepresentation: bounds) else { continue }
      order.append(id)
      if pids.contains(pid), (0...3).contains(layer), frame.width >= 360, frame.height >= 240 {
        claude.append(Win(id: id, pid: pid, layer: layer, frame: frame))
      }
    }
    return (claude, order)
  }

  func update() {
    let (claude, order) = windows()
    let main = NSScreen.screens.first?.frame.height ?? 0
    let place = Dictionary(order.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
    reattach(claude)

    for win in claude {
      guard let i = titles.firstIndex(where: { $0.window == win.id }), !titles[i].tags.isEmpty else { continue }
      if lastFrames[win.id] != win.frame { fastUntil = max(fastUntil, Date().addingTimeInterval(0.4)) }
      lastFrames[win.id] = win.frame
      titles[i].frame = win.frame
      titles[i].seen = Date()

      let titel = titles[i]
      let panel = panels[win.id] ?? make(win.id)
      let (size, box) = TagView.fit(titel.tags, titel.size, width: win.frame.width - 24)
      let x = win.frame.maxX - min(max(titel.right, 8), max(8, win.frame.width - box.width - 8)) - box.width
      let y = win.frame.minY + min(max(titel.top, 2), max(2, win.frame.height - box.height - 8))
      let frame = NSRect(x: x.rounded(), y: (main - y - box.height).rounded(), width: box.width, height: box.height)
      if panel.view.tags != titel.tags { panel.view.tags = titel.tags }
      if panel.view.size != size { panel.view.size = size }
      if panel.frame != frame { panel.setFrame(frame, display: true) }
      if panel.level.rawValue != win.layer { panel.level = NSWindow.Level(win.layer) }

      let mine = place[panel.windowNumber]
      if mine == nil { panel.orderOut(nil) }
      if mine != (place[win.id] ?? 0) - 1 { panel.order(.above, relativeTo: win.id) }
    }

    let shown = Set(claude.map(\.id)).intersection(titles.filter { !$0.tags.isEmpty }.map(\.window))
    for (id, panel) in panels where !shown.contains(id) {
      // If the window is on another Space, its title is there too and stays.
      if place[panel.windowNumber] != nil { panel.orderOut(nil) }
      if !titles.contains(where: { $0.window == id }) { panels[id] = nil }
    }
    if Date() > nextCleanup { cleanup() }
  }

  private func make(_ id: Int) -> TagPanel {
    let panel = TagPanel()
    panel.view.onClick = { [weak self] in self?.openEditor(id, $0) }
    panel.view.onDrag = { [weak self] by, isDone in
      guard let self, let win = self.windows().claude.first(where: { $0.id == id }) else { return }
      self.editor.done()
      self.edit(id) { titel in
        // Drag on from the visible spot, not from a value outside the window.
        titel.right = min(max(titel.right - by.width, 8), max(8, win.frame.width - panel.frame.width - 8))
        titel.top = min(max(titel.top - by.height, 2), max(2, win.frame.height - panel.frame.height - 8))
      }
      self.update()
      if isDone, let titel = self.titles.first(where: { $0.window == id }) {
        self.store.set(titel.right, forKey: "right")
        self.store.set(titel.top, forKey: "top")
        self.save()
      }
    }
    panels[id] = panel
    return panel
  }

  /// After Claude restarts, windows have new ids: recognise them by position.
  private func reattach(_ claude: [Win]) {
    for win in claude where !titles.contains(where: { $0.window == win.id && $0.pid == win.pid }) {
      let near = titles.firstIndex { old in
        old.pid != win.pid && zip([old.frame.minX, old.frame.minY, old.frame.width, old.frame.height],
                                  [win.frame.minX, win.frame.minY, win.frame.width, win.frame.height]).allSatisfy { abs($0 - $1) < 4 }
      }
      guard let near else { continue }
      titles[near].window = win.id
      titles[near].pid = win.pid
      save()
    }
  }

  private func cleanup() {
    nextCleanup = Date().addingTimeInterval(5)
    let there = Dictionary(windows(all: true).claude.map { ($0.id, $0.pid) }, uniquingKeysWith: { a, _ in a })
    let running = Set(there.values)
    let before = titles.count
    // Window closed while Claude runs: title goes. Claude quit: keep it for two weeks.
    titles.removeAll { there[$0.window] != $0.pid && (running.contains($0.pid) || $0.seen < Date().addingTimeInterval(-14 * 86400)) }
    if titles.count != before || !titles.isEmpty { save() }
  }
}
