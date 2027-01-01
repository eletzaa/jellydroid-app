import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/pages/start_playback.dart';

void main() {
  test('AirPlay name belongs to the TV', () {
    expect(sameTv('Wohnzimmer', 'wohnzimmer '), isTrue);
    expect(sameTv('Wohnzimmer', 'Wohnzimmer (2)'), isTrue);
    expect(sameTv('Wohnzimmer', 'Schlafzimmer'), isFalse);
    expect(sameTv('', ''), isFalse);
  });
}
