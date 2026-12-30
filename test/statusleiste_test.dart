import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/ui/kacheln.dart';
import 'package:jellydroid/ui/theme.dart';

void main() {
  Future<Brightness?> uhr(WidgetTester t, Widget oben) async {
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(800, 600), padding: EdgeInsets.only(top: 50)),
        child: Statusleiste(hell: false, child: Design(farben: Farben.tag, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [oben, const Expanded(child: SizedBox.expand())]))),
      ),
    ));
    await t.pump();
    return SystemChrome.latestStyle?.statusBarIconBrightness;
  }

  testWidgets('Uhr und Akku passen zum Grund', (t) async {
    expect(await uhr(t, const SizedBox(height: 300)), Brightness.dark);
    expect(await uhr(t, const SizedBox(height: 300, child: Titelbild(null))), Brightness.light);
    expect(await uhr(t, const SizedBox(height: 300, child: Nacht(child: ColoredBox(color: Farben.schwarz)))), Brightness.light);
  });
}
