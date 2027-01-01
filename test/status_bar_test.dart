import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellydroid/ui/theme.dart';
import 'package:jellydroid/ui/tiles.dart';

void main() {
  Future<Brightness?> clockBrightness(WidgetTester t, Widget top) async {
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(800, 600), padding: EdgeInsets.only(top: 50)),
        child: StatusBarStyle(light: false, child: Design(colors: Palette.day, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [top, const Expanded(child: SizedBox.expand())]))),
      ),
    ));
    await t.pump();
    return SystemChrome.latestStyle?.statusBarIconBrightness;
  }

  testWidgets('clock and battery match the background', (t) async {
    expect(await clockBrightness(t, const SizedBox(height: 300)), Brightness.dark);
    expect(await clockBrightness(t, const SizedBox(height: 300, child: HeroImage(null))), Brightness.light);
    expect(await clockBrightness(t, const SizedBox(height: 300, child: DarkPage(child: ColoredBox(color: Palette.black)))), Brightness.light);
  });
}
