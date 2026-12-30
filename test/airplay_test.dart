import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/pages/abspielen.dart';

void main() {
  test('AirPlay-Name gehört zum Fernseher', () {
    expect(gleicherFernseher('Wohnzimmer', 'wohnzimmer '), isTrue);
    expect(gleicherFernseher('Wohnzimmer', 'Wohnzimmer (2)'), isTrue);
    expect(gleicherFernseher('Wohnzimmer', 'Schlafzimmer'), isFalse);
    expect(gleicherFernseher('', ''), isFalse);
  });
}
