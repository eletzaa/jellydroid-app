import Foundation

/// A subtitle from an SRT file, times in seconds.
struct TimeRow: Equatable {
  let start: Double, end: Double
  let text: String
}

/// Reads SRT like the player on the TV.
enum Srt {
  static func parse(_ src: String) -> [TimeRow] {
    let timeText = /(\d+):(\d{2}):(\d{2})[,.](\d{1,3})\s*-->\s*(\d+):(\d{2}):(\d{2})[,.](\d{1,3})/
    var out: [TimeRow] = [], block: [String] = []
    func flushCue() {
      defer { block = [] }
      guard let i = block.firstIndex(where: { $0.contains(timeText) }), let m = block[i].firstMatch(of: timeText)?.output else { return }
      func s(_ h: Substring, _ m: Substring, _ s: Substring, _ ms: Substring) -> Double {
        Double(h)! * 3600 + Double(m)! * 60 + Double(s)! + Double("0." + ms)!
      }
      let text = block[(i + 1)...].joined(separator: "\n").replacingOccurrences(of: #"<[^>]+>|\{\\[^}]*\}"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
      if !text.isEmpty { out.append(TimeRow(start: s(m.1, m.2, m.3, m.4), end: s(m.5, m.6, m.7, m.8), text: text)) }
    }
    for l in src.replacingOccurrences(of: "\u{FEFF}", with: "").replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n").components(separatedBy: "\n") {
      if l.trimmingCharacters(in: .whitespaces).isEmpty { flushCue() } else { block.append(l) }
    }
    flushCue()
    return out.sorted { $0.start < $1.start }
  }

  /// Visible text at time [pos], overlapping lines below each other.
  static func at(_ l: [TimeRow], _ pos: Double) -> String? {
    var lo = 0, hi = l.count
    while lo < hi {
      let mid = (lo + hi) / 2
      if l[mid].start <= pos { lo = mid + 1 } else { hi = mid }
    }
    let t = l[max(0, lo - 8)..<lo].filter { pos < $0.end }.map(\.text)
    return t.isEmpty ? nil : t.joined(separator: "\n")
  }
}
