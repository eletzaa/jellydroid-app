import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../ui/bausteine.dart';
import '../ui/liquid.dart';

/// Display ab 600 dp an der kurzen Seite.
bool get breit {
  final d = WidgetsBinding.instance.platformDispatcher.displays.firstOrNull;
  return d != null && d.size.shortestSide / d.devicePixelRatio >= 600;
}

/// Telefone zeigen die App hochkant und den Player quer. Tablets und aufgeklappte Geräte drehen frei.
void ausrichten({bool quer = false}) {
  SystemChrome.setPreferredOrientations(breit
      ? const []
      : quer
          ? const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
          : const [DeviceOrientation.portraitUp]);
}

/// Seitenwechsel innerhalb der App. Auf dem iPhone mit Zurückwischen vom Rand.
Route<T> weg<T>(Widget page) => istIos
    ? _Seitenweg<T>(builder: (_) => page)
    : PageRouteBuilder<T>(
        transitionDuration: Zeit.kurz, reverseTransitionDuration: Zeit.raus,
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (c, a, _, w) => FadeTransition(
          opacity: a,
          child: Zeit.ruhig(c) ? w : SlideTransition(position: Tween(begin: const Offset(.07, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Zeit.weich)), child: w),
        ),
      );

/// Ohne den Schleier von Flutter über der unteren Seite. Er macht weiße Knöpfe beim Zurückgehen kurz grau.
class _Seitenweg<T> extends CupertinoPageRoute<T> {
  _Seitenweg({required super.builder});
  @override
  Color? get barrierColor => null;
}

/// Vollbild über allem: Player, "Läuft auf", Einrichtung.
class Vollbild<T> extends PageRouteBuilder<T> {
  Vollbild(this.name, Widget page)
      : super(
          settings: RouteSettings(name: name), transitionDuration: const Duration(milliseconds: 320), reverseTransitionDuration: Zeit.raus,
          pageBuilder: (_, _, _) => page,
          transitionsBuilder: (c, a, _, w) => FadeTransition(
            opacity: a,
            child: Zeit.ruhig(c) ? w : SlideTransition(position: Tween(begin: const Offset(0, .05), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Zeit.weich)), child: w),
          ),
        );
  final String name;
}

/// Navigator der Hauptseiten. Beim Wechsel des Reiters geht es zurück auf dessen erste Seite.
final innen = GlobalKey<NavigatorState>();
final aussen = Meldung.wurzel;

Future<T?> seite<T>(Widget page) => innen.currentState!.push(weg<T>(page));

/// Gerade offenes Vollbild ("player", "laeuft", "einrichten") oder null.
String? vollbild;

class Vollbildwaechter extends NavigatorObserver {
  final _stapel = <String>[];
  void _neu() => vollbild = _stapel.lastOrNull;
  @override
  void didPush(Route route, Route? previousRoute) {
    if (route is Vollbild) {
      _stapel.add(route.name);
      vollbilder.value++;
      route.completed.whenComplete(() => vollbilder.value--);
    }
    _neu();
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    if (route is Vollbild) _stapel.remove(route.name);
    _neu();
  }

  @override
  void didRemove(Route route, Route? previousRoute) => didPop(route, previousRoute);
  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    if (oldRoute is Vollbild) _stapel.remove(oldRoute.name);
    if (newRoute is Vollbild) {
      _stapel.add(newRoute.name);
      vollbilder.value++;
      newRoute.completed.whenComplete(() => vollbilder.value--);
    }
    _neu();
  }
}

/// Reiter: 0 Start, 1 Entdecken, 2 Mediathek, 3 Fernseher.
final reiter = ValueNotifier(0);
final mediathekTeil = ValueNotifier(0);

void zuReiter(int i) {
  aussen.currentState?.popUntil((r) => r.isFirst);
  innen.currentState?.popUntil((r) => r.isFirst);
  reiter.value = i;
}

void zuDownloads() {
  mediathekTeil.value = 4;
  zuReiter(2);
}
