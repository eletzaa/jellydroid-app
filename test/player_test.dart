import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/core/downloads.dart';
import 'package:jellydroid/player/srt.dart';

void main() {
  test('reads subtitles and finds them by time', () {
    final l = Srt.parse('\uFEFF1\r\n00:00:01,500 --> 00:00:03,000\r\n<i>Hallo</i>\r\nWelt\r\n\r\n2\r\n00:01:00,000 --> 00:01:02,000\r\n{\\an8}Oben\r\n');
    expect(Srt.at(l, 1000), null);
    expect(Srt.at(l, 1600), 'Hallo\nWelt');
    expect(Srt.at(l, 3000), null);
    expect(Srt.at(l, 61000), 'Oben');
  });

  test('replaces the HEVC tag only in the head of the file', () async {
    final f = File('${Directory.systemTemp.createTempSync().path}/a.mp4');
    final header = [0, 0, 0, 0, ...'stsdxxxxhev1yyyy'.codeUnits, 0, 0, 0, 0, ...'mdathev1'.codeUnits];
    await f.writeAsBytes(header);
    await Downloads.hvc1(f);
    expect(String.fromCharCodes(await f.readAsBytes()), String.fromCharCodes(header).replaceFirst('hev1', 'hvc1'));
  });
}
