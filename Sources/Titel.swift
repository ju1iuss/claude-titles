import AppKit

struct Tag: Codable, Equatable {
  var text: String
  var color: String
}

/// A title belongs to one Claude window. Its position counts from the top right corner of that window.
struct Titel: Codable {
  var window: Int
  var pid: Int32
  var frame: CGRect
  var tags: [Tag]
  var size: Double
  var right: Double
  var top: Double
  var seen = Date()
}

/// Ten soft pastels (default), then the same colours at full strength.
let colors: [(name: String, hex: String)] = [
  ("red", "#FFA8A1"), ("yellow", "#FFE299"), ("blue", "#A9CBFF"), ("green", "#AEE3B5"), ("pink", "#FFBAD6"),
  ("orange", "#FFC799"), ("teal", "#A2E1DA"), ("purple", "#CDBBFF"), ("white", "#F2F0EC"), ("black", "#1C1C1C"),
  ("hotred", "#FF3B3B"), ("hotyellow", "#FFD400"), ("hotblue", "#1F5BFF"), ("hotgreen", "#00D05A"), ("hotpink", "#FF2E93"),
  ("hotorange", "#FF7A00"), ("hotteal", "#00D6C4"), ("hotpurple", "#8A2BFF"), ("hotwhite", "#FFFFFF"), ("hotblack", "#000000"),
]

/// German names work too: "rot", "knallrot".
let german = ["rot": "red", "gelb": "yellow", "blau": "blue", "grün": "green", "gruen": "green", "türkis": "teal", "tuerkis": "teal",
              "lila": "purple", "weiß": "white", "weiss": "white", "schwarz": "black", "pink": "pink", "orange": "orange"]

func colorOf(_ word: String?) -> String? {
  guard let name = word?.lowercased() else { return nil }
  if name.range(of: "^#[0-9a-f]{6}$", options: .regularExpression) != nil { return name.uppercased() }
  let isHot = name.hasPrefix("knall")
  let word = german[isHot ? String(name.dropFirst(5)) : name].map { isHot ? "hot" + $0 : $0 } ?? name
  return colors.first { $0.name == word }?.hex
}

/// Reads "Edit red, Ads yellow 48px". A colour or a size alone changes the title that is already there.
func parse(_ args: String, tags now: [Tag], size: Double) -> (tags: [Tag], size: Double) {
  var rest = args
  var size = size
  if let hit = args.range(of: "(^|\\s)\\d{2,3}\\s?px\\b", options: [.regularExpression, .caseInsensitive]) {
    size = min(120, max(16, Double(args[hit].filter(\.isNumber)) ?? size))
    rest.removeSubrange(hit)
  }
  let parts = rest.split(separator: ",").map { $0.split(whereSeparator: \.isWhitespace).map(String.init) }.filter { !$0.isEmpty }
  if parts.isEmpty { return (now, size) }
  if !now.isEmpty, parts.allSatisfy({ $0.count == 1 && colorOf($0[0]) != nil }) {
    let tags = now.enumerated().map { i, tag in Tag(text: tag.text, color: i < parts.count ? colorOf(parts[i][0])! : tag.color) }
    return (tags, size)
  }
  let tags = parts.enumerated().map { i, words in
    let own = words.count > 1 ? colorOf(words.last) : nil
    return Tag(text: String((own == nil ? words : words.dropLast()).joined(separator: " ").prefix(60)), color: own ?? colors[i % 8].hex)
  }
  return (tags, size)
}

extension NSColor {
  convenience init(hex: String) {
    let v = Int(hex.dropFirst(), radix: 16) ?? 0xFF3B3B
    self.init(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
  }

  /// White or a very dark shade of the colour itself, whichever reads better on it.
  var ink: NSColor {
    let c = [redComponent, greenComponent, blueComponent].map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
    let light = 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
    return (light + 0.05) / 0.053 > 1.05 / (light + 0.05) ? NSColor(srgbRed: redComponent * 0.16, green: greenComponent * 0.16, blue: blueComponent * 0.16, alpha: 1) : .white
  }
}

/// Capitals whose weight changes with every letter, never the same twice in a row. The same text always
/// gets the same pattern.
let weights: [NSFont.Weight] = [.semibold, .bold, .black]

func weightsFor(_ text: String) -> [Int] {
  var seed: UInt64 = 0
  for char in text { seed = (seed * 31 + UInt64(char.utf16.first!)) & 0xFFFF_FFFF }
  var last = -1
  return text.map { char in
    if char == " " { return 0 }
    seed = (seed * 1_664_525 + 1_013_904_223) & 0xFFFF_FFFF
    let options = weights.indices.filter { $0 != last }
    last = options[Int(Double(seed) / 4_294_967_296 * Double(options.count))]
    return last
  }
}
