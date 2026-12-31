import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../ui/components.dart';
import '../ui/liquid.dart';

/// Display from 600 dp on the short side.
bool get isWide {
  final d = WidgetsBinding.instance.platformDispatcher.displays.firstOrNull;
  return d != null && d.size.shortestSide / d.devicePixelRatio >= 600;
}

/// Phones show the app upright and the player in landscape. Tablets and unfolded devices rotate freely.
void updateOrientation({bool landscape = false}) {
  SystemChrome.setPreferredOrientations(isWide
      ? const []
      : landscape
          ? const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
          : const [DeviceOrientation.portraitUp]);
}

/// Page change within the app. On the iPhone with a swipe back from the edge.
Route<T> pageRoute<T>(Widget page) => isIos
    ? _SlideRoute<T>(builder: (_) => page)
    : PageRouteBuilder<T>(
        transitionDuration: Motion.short, reverseTransitionDuration: Motion.exit,
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (c, a, _, w) => FadeTransition(
          opacity: a,
          child: Motion.reduced(c) ? w : SlideTransition(position: Tween(begin: const Offset(.07, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Motion.ease)), child: w),
        ),
      );

/// Without Flutter's veil over the lower page. It turns white buttons grey for a moment when going back.
class _SlideRoute<T> extends CupertinoPageRoute<T> {
  _SlideRoute({required super.builder});
  @override
  Color? get barrierColor => null;
}

/// Full screen above everything: player, "Läuft auf", setup.
class FullScreenRoute<T> extends PageRouteBuilder<T> {
  FullScreenRoute(this.name, Widget page)
      : super(
          settings: RouteSettings(name: name), transitionDuration: const Duration(milliseconds: 320), reverseTransitionDuration: Motion.exit,
          pageBuilder: (_, _, _) => page,
          transitionsBuilder: (c, a, _, w) => FadeTransition(
            opacity: a,
            child: Motion.reduced(c) ? w : SlideTransition(position: Tween(begin: const Offset(0, .05), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Motion.ease)), child: w),
          ),
        );
  final String name;
}

/// Navigator of the main pages. Changing the tab goes back to its first page.
final innerNavigator = GlobalKey<NavigatorState>();
final outerNavigator = Notice.navigator;

Future<T?> openPage<T>(Widget page) => innerNavigator.currentState!.push(pageRoute<T>(page));

/// Currently open full screen ("player", "nowPlaying", "setup") or null.
String? fullScreen;

class FullScreenObserver extends NavigatorObserver {
  final _stack = <String>[];
  void _refresh() => fullScreen = _stack.lastOrNull;
  @override
  void didPush(Route route, Route? previousRoute) {
    if (route is FullScreenRoute) {
      _stack.add(route.name);
      fullScreens.value++;
      route.completed.whenComplete(() => fullScreens.value--);
    }
    _refresh();
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    if (route is FullScreenRoute) _stack.remove(route.name);
    _refresh();
  }

  @override
  void didRemove(Route route, Route? previousRoute) => didPop(route, previousRoute);
  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    if (oldRoute is FullScreenRoute) _stack.remove(oldRoute.name);
    if (newRoute is FullScreenRoute) {
      _stack.add(newRoute.name);
      fullScreens.value++;
      newRoute.completed.whenComplete(() => fullScreens.value--);
    }
    _refresh();
  }
}

/// Tabs: 0 home, 1 discover, 2 library, 3 TV.
final currentTab = ValueNotifier(0);
final librarySection = ValueNotifier(0);

void goToTab(int i) {
  outerNavigator.currentState?.popUntil((r) => r.isFirst);
  innerNavigator.currentState?.popUntil((r) => r.isFirst);
  currentTab.value = i;
}

void goToDownloads() {
  librarySection.value = 4;
  goToTab(2);
}
