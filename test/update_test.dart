import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/core/store.dart';
import 'package:jellydroid/core/tv.dart';
import 'package:jellydroid/core/update.dart';
import 'package:jellydroid/pages/update.dart';
import 'package:jellydroid/ui/bausteine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'oberflaeche_test.dart' show huelle;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Store.init();
  });

  test('Versionen', () {
    expect(Update.vergleiche('1.9', '1.10'), lessThan(0));
    expect(Update.vergleiche('1.31', '1.31'), 0);
    expect(Update.vergleiche('2.0', '1.99'), greaterThan(0));
    expect(Update.hoechste(['Jellydroid-V1.9.apk', 'Jellydroid-V1.32.apk', 'Jellydroid-V1.40.apk.txt', 'archiv']), '1.32');
    expect(Update.hoechste(['archiv']), isNull);
    final z = Update.zeilen('# key\tab\tname\tseite\na\t1.30\tAlt\t-\r\nb\t1.32\tNeu\tairplay\nc\t1.33\tSpäter\t-\n');
    expect(Update.neuerungen(z, '1.31', '1.32'), ['Neu']);
  });

  test('Verlauf: Fernseher startet nach der Installation neu', () {
    void da(String? ver, [String phase = 'idle']) {
      tv.link = ver == null ? TvLink.away : TvLink.connected;
      tv.state = ver == null ? null : {'tv': {'ver': ver}, 'todo': 1, 'update': {'phase': phase, 'pct': 42}};
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      tv.notifyListeners();
    }

    update.ziel = '1.32';
    da('1.31', 'loading');
    expect((update.phase, update.prozent), ('loading', 42));
    da('1.31', 'installing');
    da(null);
    expect((update.ziel, update.offen), ('1.32', 0));
    da('1.32');
    expect((update.ziel, update.fertig, update.offen), (null, '1.32', 1));
    // am Fernseher abgebrochen
    update.ziel = '1.33';
    da('1.32', 'confirm');
    da('1.32');
    expect((update.ziel, update.fertig), (null, '1.32'));
    da(null);
  });

  testWidgets('Einrichten: Schalter blendet weitere Felder ein', (t) async {
    final s = _Tv();
    await t.pumpWidget(huelle(Grund(child: FunktionenSeite(ruf: s.call))));
    await t.pump();
    expect(find.text('AirPlay'), findsOneWidget);
    expect(find.text('Fertiges'), findsNothing);
    await t.tap(find.text('AirPlay-Empfänger'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(s.letzte, {'key': 'airplay', 'field': 'on', 'value': true});
    // eingerichtet, bleibt aber stehen
    expect(find.text('Code beim Verbinden verlangen'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}

class _Tv {
  bool an = false;
  Map<String, dynamic>? letzte;
  Future<dynamic> call(String m, [Map<String, dynamic>? p]) async {
    letzte = p;
    if (p?['value'] is bool) an = p!['value'];
    return {
      'features': [
        {'key': 'airplay', 'name': 'AirPlay', 'done': an, 'fields': [
          {'id': 'on', 'label': 'AirPlay-Empfänger', 'type': 'toggle', 'value': an},
          if (an) {'id': 'pin', 'label': 'Code beim Verbinden verlangen', 'type': 'toggle', 'value': false},
        ]},
        {'key': 'x', 'name': 'Fertiges', 'done': true, 'fields': []},
      ],
    };
  }
}
