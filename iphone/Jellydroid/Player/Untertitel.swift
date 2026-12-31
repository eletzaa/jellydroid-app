import Foundation

/// Ein Untertitel aus einer SRT-Datei, Zeiten in Sekunden.
struct Zeitzeile: Equatable {
  let start: Double, end: Double
  let text: String
}

/// Liest SRT wie der Player am Fernseher.
enum Srt {
  static func parse(_ src: String) -> [Zeitzeile] {
    let zeit = /(\d+):(\d{2}):(\d{2})[,.](\d{1,3})\s*-->\s*(\d+):(\d{2}):(\d{2})[,.](\d{1,3})/
    var out: [Zeitzeile] = [], block: [String] = []
    func fertig() {
      defer { block = [] }
      guard let i = block.firstIndex(where: { $0.contains(zeit) }), let m = block[i].firstMatch(of: zeit)?.output else { return }
      func s(_ h: Substring, _ m: Substring, _ s: Substring, _ ms: Substring) -> Double {
        Double(h)! * 3600 + Double(m)! * 60 + Double(s)! + Double("0." + ms)!
      }
      let text = block[(i + 1)...].joined(separator: "\n").replacingOccurrences(of: #"<[^>]+>|\{\\[^}]*\}"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
      if !text.isEmpty { out.append(Zeitzeile(start: s(m.1, m.2, m.3, m.4), end: s(m.5, m.6, m.7, m.8), text: text)) }
    }
    for l in src.replacingOccurrences(of: "\u{FEFF}", with: "").replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n").components(separatedBy: "\n") {
      if l.trimmingCharacters(in: .whitespaces).isEmpty { fertig() } else { block.append(l) }
    }
    fertig()
    return out.sorted { $0.start < $1.start }
  }

  /// Sichtbarer Text zur Zeit [pos], überlappende Zeilen untereinander.
  static func at(_ l: [Zeitzeile], _ pos: Double) -> String? {
    var lo = 0, hi = l.count
    while lo < hi {
      let mid = (lo + hi) / 2
      if l[mid].start <= pos { lo = mid + 1 } else { hi = mid }
    }
    let t = l[max(0, lo - 8)..<lo].filter { pos < $0.end }.map(\.text)
    return t.isEmpty ? nil : t.joined(separator: "\n")
  }
}
