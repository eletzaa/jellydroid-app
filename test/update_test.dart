import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/core/store.dart';
import 'package:jellydroid/core/tv.dart';
import 'package:jellydroid/core/update.dart';
import 'package:jellydroid/pages/update.dart';
import 'package:jellydroid/ui/components.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'interface_test.dart' show wrap;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Store.init();
  });

  test('versions', () {
    expect(Update.compare('1.9', '1.10'), lessThan(0));
    expect(Update.compare('1.31', '1.31'), 0);
    expect(Update.compare('2.0', '1.99'), greaterThan(0));
    expect(Update.newest(['Jellydroid-V1.9.apk', 'Jellydroid-V1.32.apk', 'Jellydroid-V1.40.apk.txt', 'archiv']), '1.32');
    expect(Update.newest(['archiv']), isNull);
    final z = Update.rows('# key\tab\tname\tseite\na\t1.30\tAlt\t-\r\nb\t1.32\tNeu\tairplay\nc\t1.33\tSpäter\t-\n');
    expect(Update.featuresBetween(z, '1.31', '1.32'), ['Neu']);
  });

  test('sequence: TV restarts after the installation', () {
    void report(String? ver, [String phase = 'idle']) {
      tv.link = ver == null ? TvLink.away : TvLink.connected;
      tv.state = ver == null ? null : {'tv': {'ver': ver}, 'todo': 1, 'update': {'phase': phase, 'pct': 42}};
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      tv.notifyListeners();
    }

    update.targetVersion = '1.32';
    report('1.31', 'loading');
    expect((update.phase, update.percent), ('loading', 42));
    report('1.31', 'installing');
    report(null);
    expect((update.targetVersion, update.pending), ('1.32', 0));
    report('1.32');
    expect((update.targetVersion, update.finished, update.pending), (null, '1.32', 1));
    // cancelled on the TV
    update.targetVersion = '1.33';
    report('1.32', 'confirm');
    report('1.32');
    expect((update.targetVersion, update.finished), (null, '1.32'));
    report(null);
  });

  testWidgets('setup: a switch shows more fields', (t) async {
    final s = _Tv();
    await t.pumpWidget(wrap(PageBackground(child: FeaturesPage(caller: s.call))));
    await t.pump();
    expect(find.text('AirPlay'), findsOneWidget);
    expect(find.text('Fertiges'), findsNothing);
    await t.tap(find.text('AirPlay-Empfänger'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(s.last, {'key': 'airplay', 'field': 'on', 'value': true});
    // set up, but stays in place
    expect(find.text('Code beim Verbinden verlangen'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}

class _Tv {
  bool on = false;
  Map<String, dynamic>? last;
  Future<dynamic> call(String m, [Map<String, dynamic>? p]) async {
    last = p;
    if (p?['value'] is bool) on = p!['value'];
    return {
      'features': [
        {'key': 'airplay', 'name': 'AirPlay', 'done': on, 'fields': [
          {'id': 'on', 'label': 'AirPlay-Empfänger', 'type': 'toggle', 'value': on},
          if (on) {'id': 'pin', 'label': 'Code beim Verbinden verlangen', 'type': 'toggle', 'value': false},
        ]},
        {'key': 'x', 'name': 'Fertiges', 'done': true, 'fields': []},
      ],
    };
  }
}
