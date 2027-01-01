import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/core/downloads.dart';
import 'package:jellydroid/core/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('takes over settings saved under the old German keys', () async {
    SharedPreferences.setMockInitialValues({
      'device_id': 'jellydroid-handy-1', 'fertig': true, 'versteckt': ['a'], 'suchen': ['b'], 'merken': '{"k":{}}', 'stellen': '{"m":[1,2]}', 'stand.anfragen': '{"r":5}', 'stand.folgen': '["e"]',
    });
    await Store.init();
    expect(Store.deviceId, 'jellydroid-handy-1');
    expect(Store.prefs.getBool('setup_done'), isTrue);
    expect(Store.prefs.getStringList('hidden'), ['a']);
    expect(Store.prefs.getStringList('searches'), ['b']);
    expect(Store.json('marked'), {'k': <String, Object?>{}});
    expect(Store.json('positions'), {'m': [1, 2]});
    expect(Store.json('seen.requests'), {'r': 5});
    expect(Store.json('seen.episodes'), ['e']);
    expect(Store.prefs.getKeys(), {'device_id', 'setup_done', 'hidden', 'searches', 'marked', 'positions', 'seen.requests', 'seen.episodes'});
  });

  test('reads downloads saved with the old German states', () {
    String state(String s) => Download.fromJson({
          'media': {'id': 'm', 'type': 'Movie', 'name': 'M', 'runtime': 0}, 'q': 0, 'size': 1, 'state': s, 'file': 'film.mp4', 'progress': 1, 'subs': <Object>[], 'audios': <Object>[],
        }).state;
    expect(['warten', 'laden', 'pause', 'fertig', 'fehler'].map(state), ['waiting', 'loading', 'paused', 'done', 'failed']);
    expect(state('done'), 'done');
  });
}
