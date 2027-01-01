/// One subtitle from an SRT file, times in milliseconds.
class SubtitleLine {
  const SubtitleLine(this.start, this.end, this.text);
  final int start, end;
  final String text;
}

/// Reads SRT like the player on the TV.
class Srt {
  static final _time = RegExp(r'(\d+):(\d{2}):(\d{2})[,.](\d{1,3})\s*-->\s*(\d+):(\d{2}):(\d{2})[,.](\d{1,3})');
  static final _tags = RegExp(r'<[^>]+>|\{\\[^}]*\}');

  static List<SubtitleLine> parse(String src) {
    final out = <SubtitleLine>[];
    for (final b in src.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split(RegExp(r'\n\s*\n'))) {
      final lines = b.replaceAll('\uFEFF', '').trim().split('\n'), i = lines.indexWhere(_time.hasMatch);
      if (i < 0) continue;
      final m = _time.firstMatch(lines[i])!;
      int ms(int g) => int.parse(m[g]!) * 3600000 + int.parse(m[g + 1]!) * 60000 + int.parse(m[g + 2]!) * 1000 + int.parse(m[g + 3]!.padRight(3, '0'));
      final text = lines.skip(i + 1).map((l) => l.replaceAll(_tags, '')).join('\n').trim();
      if (text.isNotEmpty) out.add(SubtitleLine(ms(1), ms(5), text));
    }
    return out..sort((a, b) => a.start.compareTo(b.start));
  }

  /// Visible text at [pos], overlapping lines below each other.
  static String? at(List<SubtitleLine> l, int pos) {
    var lo = 0, hi = l.length - 1, idx = -1;
    while (lo <= hi) {
      final mid = (lo + hi) ~/ 2;
      if (l[mid].start <= pos) {
        idx = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    final hits = [for (var i = idx; i >= 0 && idx - i < 8; i--) if (pos < l[i].end) l[i].text];
    return hits.isEmpty ? null : hits.reversed.join('\n');
  }
}
