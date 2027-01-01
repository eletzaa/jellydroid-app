import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/player/native.dart';
import 'package:jellydroid/ui/components.dart';

/// What iOS gets to see: one view per group, with every button's place and number in it.
void main() {
  testWidgets('glass group: one view, right places, taps arrive', (t) async {
    const codec = StandardMethodCodec();
    final views = <int, Map<Object?, Object?>>{};
    final m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(SystemChannels.platform_views, (c) async {
      if (c.method != 'create') return null;
      final a = c.arguments as Map<Object?, Object?>, id = a['id']! as int;
      views[id] = const StandardMessageCodec().decodeMessage(ByteData.sublistView(a['params']! as Uint8List)) as Map<Object?, Object?>;
      m.setMockMethodCallHandler(MethodChannel('${a['viewType']}/$id'), (c) async {
        views[id] = c.arguments as Map<Object?, Object?>;
        return null;
      });
      return null;
    });
    Native.glass = true;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final taps = <String>[];
    var showThird = false;
    late StateSetter redraw;
    await t.pumpWidget(CupertinoApp(
      home: Design(colors: Palette.night, child: Align(alignment: Alignment.topLeft, child: StatefulBuilder(builder: (_, set) {
        redraw = set;
        return GlassGroup(child: Row(mainAxisSize: MainAxisSize.min, spacing: 10, children: [
          RoundButton('back', 'Zurück', onTap: () => taps.add('back')),
          RoundButton('cast', 'Abspielen auf', size: 48, onTap: () => taps.add('cast')),
          if (showThird) RoundButton('info', 'Details', onTap: () {}),
        ]));
      }))),
    ));
    Future<void> waitFor() async {
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    await waitFor();
    expect(views.length, 1);
    List<Map<Object?, Object?>> buttons() => (views.values.single['buttons']! as List).cast();
    expect([for (final k in buttons()) k['label']], ['Zurück', 'Abspielen auf']);
    expect([for (final k in buttons()) k['x']], [12.0, 68.0]);
    expect(buttons().every((k) => k['image'] != null), isTrue);

    m.handlePlatformMessage('jellydroid/glass_group/${views.keys.single}', codec.encodeMethodCall(MethodCall('tap', buttons()[1]['id'])), (_) {});
    await t.pump();
    expect(taps, ['cast']);

    redraw(() => showThird = true);
    await waitFor();
    expect(views.length, 1);
    expect(buttons().map((k) => k['x']), [12.0, 68.0, 128.0]);
    redraw(() => showThird = false);
    await waitFor();
    expect(buttons().length, 2);
    await t.pumpWidget(const SizedBox());
    Native.glass = false;
    debugDefaultTargetPlatformOverride = null;
  });
}
