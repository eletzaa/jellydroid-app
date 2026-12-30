# Graph Report - jellydroid-app  (2026-12-30)

## Corpus Check
- 66 files · ~49,262 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 41 file(s) not represented in the graph (top: .xml 12, .ttf 6, (none) 5)
- WARNING: 41 of 129 files seen (32%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 1848 nodes · 2524 edges · 91 communities (58 shown, 33 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS · INFERRED: 7 edges (avg confidence: 0.76)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `268cd581`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- bausteine.dart
- tv.dart
- play.dart
- PlayerBridge
- models.dart
- einrichten.dart
- app.dart
- jellyfin.dart
- cast.dart
- laeuft.dart
- core/downloads.dart
- fernseher.dart
- player.dart
- dependencies
- StatelessWidget
- seerr.dart
- State
- store.dart
- kacheln.dart
- detail.dart
- package:cupertino_ui/cupertino_ui.dart
- native.dart
- entdecken.dart
- shell.dart
- _
- tv_crypto.dart
- abspielen.dart
- mediathek.dart
- notify.dart
- main.dart
- AppDelegate
- einstellungen.dart
- wege.dart
- discovery.dart
- cast_test.dart
- PlayerBridge
- feedback.yml
- iPhone-App zu TestFlight
- integration_test/player_test.dart
- MainActivity
- icons.dart
- bool get
- tv_crypto_test.dart
- feedback.py
- .build
- ChangeNotifier
- _ZeitgeberState
- analysis_options.yaml
- CustomPainter
- testflight.yml
- srt.dart
- pruefen.yml
- iphone
- _Oval
- AnmeldeForm
- EinrichtenSeite
- ScanSeite
- _TvWahl
- steps
- GlasFactory
- VideoView
- package:cupertino_ui/cupertino_ui.dart
- LaeuftSeite
- _Blattweg
- android
- ios
- _Wiederhole
- _SeerrPasswort
- AppDelegate
- with
- Wischfeld
- pruefen
- testfilme.sh script
- net.dart
- dart:async
- Exception
- _JellydroidState
- _Laut

## God Nodes (most connected - your core abstractions)
1. `PlayerBridge` - 43 edges
2. `_` - 36 edges
3. `PlayerBridge` - 34 edges
4. `dependencies` - 17 edges
5. `signieren()` - 11 edges
6. `VideoView` - 9 edges
7. `MainActivity` - 8 edges
8. `GlasFactory` - 8 edges
9. `VideoHost` - 8 edges
10. `melde()` - 7 edges

## Surprising Connections (you probably didn't know these)
- `MainActivity` --references--> `PlayerBridge`  [EXTRACTED]
  android/app/src/main/kotlin/de/jellydroid/app/MainActivity.kt → android/app/src/main/kotlin/de/jellydroid/app/PlayerBridge.kt

## Import Cycles
- None detected.

## Communities (91 total, 33 thin omitted)

### Community 0 - "bausteine.dart"
Cohesion: 0.02
Nodes (101): _a, action, actions, adresse, align, back, barrierColor, barrierDismissible (+93 more)

### Community 1 - "tv.dart"
Cohesion: 0.03
Nodes (65): active, adopt, allKeys, at, audio, call, close, cmd (+57 more)

### Community 2 - "play.dart"
Cohesion: 0.03
Nodes (68): active, airplay, airplayName, _apply, aspect, at, audios, _castState (+60 more)

### Community 4 - "models.dart"
Cohesion: 0.03
Nodes (53): channels, childCount, clock, codec, contains, end, episodes, external (+45 more)

### Community 5 - "einrichten.dart"
Cohesion: 0.03
Nodes (54): Pairing, _art, _b, benutzer, _bisVerbunden, build, _busy, _c (+46 more)

### Community 6 - "app.dart"
Cohesion: 0.04
Nodes (47): _b, bitraten, changed, design, discover, _due, fehler, finish (+39 more)

### Community 7 - "jellyfin.dart"
Cohesion: 0.04
Nodes (52): appVersion, auth, boxItems, byGenre, continueWatching, _device, episodes, _fields (+44 more)

### Community 8 - "cast.dart"
Cohesion: 0.04
Nodes (45): active, _again, _app, _ask, _at, _buf, CastFrame, _clear (+37 more)

### Community 9 - "laeuft.dart"
Cohesion: 0.04
Nodes (44): art, audio, blurry, build, createState, dispose, dur, Fensterkopf (+36 more)

### Community 10 - "core/downloads.dart"
Cohesion: 0.04
Nodes (45): add, after, bitrate, _dir, done, Download, estimate, file (+37 more)

### Community 11 - "fernseher.dart"
Cohesion: 0.04
Nodes (43): a, _alleApps, _an, AppKachel, AppReihe, banner, build, c (+35 more)

### Community 12 - "player.dart"
Cohesion: 0.05
Nodes (40): _bau, _bleibt, build, _c, createState, dispose, _einstellungen, _feld (+32 more)

### Community 13 - "dependencies"
Cohesion: 0.05
Nodes (38): dependencies, background_downloader, bonsoir, cached_network_image, connectivity_plus, cupertino_ui, flutter, flutter_local_notifications (+30 more)

### Community 14 - "StatelessWidget"
Cohesion: 0.05
Nodes (36): AnmeldenSeite, Codefeld, _Fund, _Mosaik, _Schritte, Aufklapp, Auftritt, Auswahl (+28 more)

### Community 15 - "seerr.dart"
Cohesion: 0.06
Nodes (30): adopt, _ago, check, _cookie, detail, _finish, _list, loggedIn (+22 more)

### Community 16 - "State"
Cohesion: 0.09
Nodes (32): GeraeteListe, _GeraeteListeState, DetailSeite, _DetailSeiteState, KontenSeite, _KontenSeiteState, LizenzenSeite, _LizenzenSeiteState (+24 more)

### Community 18 - "store.dart"
Cohesion: 0.10
Nodes (13): deviceId, init, json, _mobile, prefs, randomBytes, randomId, _rnd (+5 more)

### Community 19 - "kacheln.dart"
Cohesion: 0.07
Nodes (21): auf, Bildzeile, build, da, ersatz, Gesehen, hoehe, jetzt (+13 more)

### Community 20 - "detail.dart"
Cohesion: 0.06
Nodes (27): Source, build, createState, _datei, _dateiinfo, _dienst, dispose, _fehlt (+19 more)

### Community 21 - "package:cupertino_ui/cupertino_ui.dart"
Cohesion: 0.08
Nodes (15): AnfragenSeite, build, _st, _stufe, build, DownloadListe, loeschen, nurFertige (+7 more)

### Community 22 - "native.dart"
Cohesion: 0.06
Nodes (30): airplay, audio, autoPip, brightness, build, _caps, close, da (+22 more)

### Community 23 - "entdecken.dart"
Cohesion: 0.08
Nodes (24): _art, _b, build, _c, createState, _da, dispose, EntdeckenSeite (+16 more)

### Community 24 - "shell.dart"
Cohesion: 0.06
Nodes (24): _bau, _blass, build, builder, children, controller, createState, dispose (+16 more)

### Community 25 - "_"
Cohesion: 0.06
Nodes (31): _, a, avatare, bildglas, build, child, dark, Design (+23 more)

### Community 26 - "tv_crypto.dart"
Cohesion: 0.07
Nodes (23): _bytes, _curve, _d, derive, hmac, _int, join, _key (+15 more)

### Community 27 - "abspielen.dart"
Cohesion: 0.08
Nodes (18): abspielen, anfrageBlatt, build, chromecast, createState, diesesGeraet, _ersetze, geraeteBlatt (+10 more)

### Community 28 - "mediathek.dart"
Cohesion: 0.08
Nodes (21): Media, _anzahl, build, children, createState, dispose, _f, _fehler (+13 more)

### Community 29 - "notify.dart"
Cohesion: 0.10
Nodes (11): ask, _aufgabe, check, _da, hintergrund, init, Notify, _p (+3 more)

### Community 30 - "main.dart"
Cohesion: 0.10
Nodes (12): build, createState, didChangeAppLifecycleState, didChangeMetrics, didChangePlatformBrightness, didPushRouteInformation, initState, _link (+4 more)

### Community 31 - "AppDelegate"
Cohesion: 0.16
Nodes (9): AVFoundation, AVKit, Flutter, SceneDelegate, RunnerTests, MediaPlayer, Testing, UIKit (+1 more)

### Community 32 - "einstellungen.dart"
Cohesion: 0.10
Nodes (15): alle, build, createState, DownloadsEinstellen, EinstellungenSeite, initState, _jf, MitteilungenListe (+7 more)

### Community 33 - "wege.dart"
Cohesion: 0.10
Nodes (16): ausrichten, aussen, didPop, didPush, didRemove, didReplace, innen, mediathekTeil (+8 more)

### Community 34 - "discovery.dart"
Cohesion: 0.11
Nodes (11): _all, attrs, _d, Found, host, port, restart, start (+3 more)

### Community 35 - "cast_test.dart"
Cohesion: 0.11
Nodes (13): _antwort, Empfaenger, gestartet, letzte, log, main, medien, s (+5 more)

### Community 37 - "feedback.yml"
Cohesion: 0.07
Nodes (28): name, runs-on, steps, timeout-minutes, concurrency, group, ASC_ISSUER_ID, ASC_KEY_ID (+20 more)

### Community 38 - "iPhone-App zu TestFlight"
Cohesion: 0.13
Nodes (13): Bauen, Jellydroid für iPhone und Android, Lizenz, 1. App-ID anlegen, 2. App in App Store Connect anlegen, 3. API-Schlüssel, 4. Secrets eintragen, 5. Hochladen (+5 more)

### Community 39 - "integration_test/player_test.dart"
Cohesion: 0.12
Nodes (9): arten, fehler, main, oeffne, pos, server, stand, warte (+1 more)

### Community 42 - "icons.dart"
Cohesion: 0.18
Nodes (7): build, color, has, Ic, name, _p, size

### Community 43 - "bool get"
Cohesion: 0.40
Nodes (3): datei, istIos, _wie

### Community 44 - "tv_crypto_test.dart"
Cohesion: 0.22
Nodes (3): hex, main, un

### Community 45 - "feedback.py"
Cohesion: 0.09
Nodes (20): ablegen(), apple(), b64(), bekannte(), github(), hole(), kurz(), main() (+12 more)

### Community 47 - "ChangeNotifier"
Cohesion: 0.25
Nodes (7): App, Cast, Finder, Downloads, Tv, TvApps, Play

### Community 48 - "_ZeitgeberState"
Cohesion: 0.29
Nodes (6): Zeitgeber, _ZeitgeberState, Dreher, _DreherState, Liste, _ListeState

### Community 49 - "analysis_options.yaml"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 51 - "CustomPainter"
Cohesion: 0.50
Nodes (3): _Ecken, _Punkte, _Bogen

### Community 53 - "testflight.yml"
Cohesion: 0.06
Nodes (30): concurrency, group, defaults, run, env, APPLE_TEAM_ID, ASC_ISSUER_ID, ASC_KEY_ID (+22 more)

### Community 54 - "srt.dart"
Cohesion: 0.18
Nodes (8): at, end, parse, Srt, _tags, text, _time, Zeitzeile

### Community 55 - "pruefen.yml"
Cohesion: 0.20
Nodes (9): concurrency, cancel-in-progress, group, env, FLUTTER, jobs, name, permissions (+1 more)

### Community 56 - "iphone"
Cohesion: 0.22
Nodes (9): iphone, default, description, type, on, pull_request, workflow_dispatch, paths-ignore (+1 more)

### Community 63 - "steps"
Cohesion: 0.39
Nodes (8): steps, steps, steps, if, name, run, timeout-minutes, uses

### Community 64 - "GlasFactory"
Cohesion: 0.11
Nodes (4): GlasFactory, .da, Glasflaeche, VideoFactory

### Community 65 - "VideoView"
Cohesion: 0.14
Nodes (4): VideoHost, VideoView, .layerClass, .playerLayer

### Community 66 - "package:cupertino_ui/cupertino_ui.dart"
Cohesion: 0.16
Nodes (3): huelle, main, main

### Community 75 - "android"
Cohesion: 0.33
Nodes (6): env, name, runs-on, timeout-minutes, ANDROID_AVD_HOME, android

### Community 76 - "ios"
Cohesion: 0.40
Nodes (5): if, name, runs-on, timeout-minutes, ios

### Community 82 - "with"
Cohesion: 0.40
Nodes (5): with, distribution, java-version, name, path

### Community 84 - "pruefen"
Cohesion: 0.50
Nodes (4): pruefen, name, runs-on, timeout-minutes

### Community 86 - "net.dart"
Cohesion: 0.15
Nodes (10): body, cleanUrl, code, cookies, enc, _http, json, Reply (+2 more)

## Knowledge Gaps
- **1007 isolated node(s):** `_pip`, `_wache`, `main`, `createState`, `initState` (+1002 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1325 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **33 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `_` connect `_` to `package:cupertino_ui/cupertino_ui.dart`, `package:cupertino_ui/cupertino_ui.dart`?**
  _High betweenness centrality (0.029) - this node is a cross-community bridge._
- **What connects `_pip`, `_wache`, `main` to the rest of the system?**
  _1007 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `bausteine.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.015384615384615385 - nodes in this community are weakly interconnected._
- **Should `tv.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.02702702702702703 - nodes in this community are weakly interconnected._
- **Should `play.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.0273972602739726 - nodes in this community are weakly interconnected._
- **Should `PlayerBridge` be split into smaller, more focused modules?**
  _Cohesion score 0.12535612535612536 - nodes in this community are weakly interconnected._
- **Should `models.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.029411764705882353 - nodes in this community are weakly interconnected._