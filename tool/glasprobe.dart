import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

void main() => runApp(CupertinoApp(debugShowCheckedModeBanner: false, home: DecoratedBox(
      decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFFFB050), Color(0xFFE05060), Color(0xFF60A0FF)])),
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 100, 16, 100), child: UiKitView(viewType: 'jellydroid/probe', creationParamsCodec: const StandardMessageCodec(), creationParams: const <String, Object?>{},
        gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)})),
    )));
