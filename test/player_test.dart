import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/core/downloads.dart';
import 'package:jellydroid/player/srt.dart';

void main() {
  test('Untertitel lesen und zur Zeit finden', () {
    final l = Srt.parse('\uFEFF1\r\n00:00:01,500 --> 00:00:03,000\r\n<i>Hallo</i>\r\nWelt\r\n\r\n2\r\n00:01:00,000 --> 00:01:02,000\r\n{\\an8}Oben\r\n');
    expect(Srt.at(l, 1000), null);
    expect(Srt.at(l, 1600), 'Hallo\nWelt');
    expect(Srt.at(l, 3000), null);
    expect(Srt.at(l, 61000), 'Oben');
  });

  test('HEVC-Kennung wird nur im Kopf der Datei ersetzt', () async {
    final f = File('${Directory.systemTemp.createTempSync().path}/a.mp4');
    final kopf = [0, 0, 0, 0, ...'stsdxxxxhev1yyyy'.codeUnits, 0, 0, 0, 0, ...'mdathev1'.codeUnits];
    await f.writeAsBytes(kopf);
    await Downloads.hvc1(f);
    expect(String.fromCharCodes(await f.readAsBytes()), String.fromCharCodes(kopf).replaceFirst('hev1', 'hvc1'));
  });
}
