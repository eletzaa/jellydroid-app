import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/player/native.dart';
import 'package:jellydroid/ui/bausteine.dart';

/// Was iOS zu sehen bekommt: eine Ansicht je Gruppe, darin jeder Knopf mit Ort und Nummer.
void main() {
  testWidgets('Glasgruppe: eine Ansicht, richtige Orte, Tipp kommt an', (t) async {
    const codec = StandardMethodCodec();
    final ansichten = <int, Map<Object?, Object?>>{};
    final m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(SystemChannels.platform_views, (c) async {
      if (c.method != 'create') return null;
      final a = c.arguments as Map<Object?, Object?>, id = a['id']! as int;
      ansichten[id] = const StandardMessageCodec().decodeMessage(ByteData.sublistView(a['params']! as Uint8List)) as Map<Object?, Object?>;
      m.setMockMethodCallHandler(MethodChannel('${a['viewType']}/$id'), (c) async {
        ansichten[id] = c.arguments as Map<Object?, Object?>;
        return null;
      });
      return null;
    });
    Native.glas = true;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final tipps = <String>[];
    var drei = false;
    late StateSetter neu;
    await t.pumpWidget(CupertinoApp(
      home: Design(farben: Farben.nacht, child: Align(alignment: Alignment.topLeft, child: StatefulBuilder(builder: (_, set) {
        neu = set;
        return GlasGruppe(child: Row(mainAxisSize: MainAxisSize.min, spacing: 10, children: [
          Rund('back', 'Zurück', onTap: () => tipps.add('back')),
          Rund('cast', 'Abspielen auf', size: 48, onTap: () => tipps.add('cast')),
          if (drei) Rund('info', 'Details', onTap: () {}),
        ]));
      }))),
    ));
    Future<void> warte() async {
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    await warte();
    expect(ansichten.length, 1);
    List<Map<Object?, Object?>> tasten() => (ansichten.values.single['tasten']! as List).cast();
    expect([for (final k in tasten()) k['label']], ['Zurück', 'Abspielen auf']);
    expect([for (final k in tasten()) k['x']], [12.0, 68.0]);
    expect(tasten().every((k) => k['bild'] != null), isTrue);

    m.handlePlatformMessage('jellydroid/glasgruppe/${ansichten.keys.single}', codec.encodeMethodCall(MethodCall('tipp', tasten()[1]['id'])), (_) {});
    await t.pump();
    expect(tipps, ['cast']);

    neu(() => drei = true);
    await warte();
    expect(ansichten.length, 1);
    expect(tasten().map((k) => k['x']), [12.0, 68.0, 128.0]);
    neu(() => drei = false);
    await warte();
    expect(tasten().length, 2);
    await t.pumpWidget(const SizedBox());
    Native.glas = false;
    debugDefaultTargetPlatformOverride = null;
  });
}
