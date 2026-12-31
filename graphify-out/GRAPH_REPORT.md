# Graph Report - jellydroid-app  (2026-12-31)

## Corpus Check
- 79 files · ~62,225 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 42 file(s) not represented in the graph (top: .xml 12, .ttf 6, (none) 5)
- WARNING: 42 of 154 files seen (27%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 2241 nodes · 3197 edges · 104 communities (73 shown, 31 thin omitted)
- Extraction: 99% EXTRACTED · 1% INFERRED · 0% AMBIGUOUS · INFERRED: 17 edges (avg confidence: 0.8)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `61e98d11`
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
- StatefulWidget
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
- Glasrand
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
- tippen.yml
- feedback.py
- .build
- ChangeNotifier
- AppDelegate
- analysis_options.yaml
- CustomPainter
- liquid.dart
- testflight.yml
- srt.dart
- pruefen.yml
- iphone
- _Oval
- package:flutter_test/flutter_test.dart
- Player.swift
- Glastaste
- GlasFactory
- steps
- String
- VideoView
- package:cupertino_ui/cupertino_ui.dart
- _JellydroidState
- _Blattweg
- android
- ios
- List
- core/update.dart
- VideoView
- with
- iphone
- testfilme.sh script
- Taste
- dart:async
- concurrency
- Glastabs
- pages/update.dart
- update_test.dart
- AnmeldeForm
- _NativState
- FernseherSeite
- _SeerrPasswort
- _TvWahl
- bilder.dart
- _ZeitgeberState
- EinrichtenSeite
- steps
- ScanSeite

## God Nodes (most connected - your core abstractions)
1. `PlayerBridge` - 47 edges
2. `_` - 37 edges
3. `PlayerBridge` - 34 edges
4. `Glastaste` - 19 edges
5. `dependencies` - 17 edges
6. `Glasrand` - 16 edges
7. `GlasFactory` - 11 edges
8. `Glastabs` - 11 edges
9. `signieren()` - 11 edges
10. `Art` - 10 edges

## Surprising Connections (you probably didn't know these)
- `punkt()` --calls--> `stand()`  [INFERRED]
  tool/tippen.py → tool/feedback.py
- `MainActivity` --references--> `PlayerBridge`  [EXTRACTED]
  android/app/src/main/kotlin/de/jellydroid/app/MainActivity.kt → android/app/src/main/kotlin/de/jellydroid/app/PlayerBridge.kt
- `bild()` --calls--> `lauf()`  [INFERRED]
  tool/tippen.py → tool/signieren.py

## Import Cycles
- None detected.

## Communities (104 total, 31 thin omitted)

### Community 0 - "bausteine.dart"
Cohesion: 0.01
Nodes (115): _a, abstand, action, actions, adresse, align, _an, back (+107 more)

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
Nodes (58): Pairing, AnmeldenSeite, _art, _b, benutzer, _bisVerbunden, build, _busy (+50 more)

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
Nodes (45): art, audio, blurry, build, createState, dispose, dur, Fensterkopf (+37 more)

### Community 10 - "core/downloads.dart"
Cohesion: 0.04
Nodes (45): add, after, bitrate, _dir, done, Download, estimate, file (+37 more)

### Community 11 - "fernseher.dart"
Cohesion: 0.04
Nodes (47): a, _alleApps, _an, AppKachel, AppReihe, banner, build, c (+39 more)

### Community 12 - "player.dart"
Cohesion: 0.05
Nodes (36): _bau, _bleibt, build, _c, createState, dispose, _einstellungen, _feld (+28 more)

### Community 13 - "dependencies"
Cohesion: 0.05
Nodes (38): dependencies, background_downloader, bonsoir, cached_network_image, connectivity_plus, cupertino_ui, flutter, flutter_local_notifications (+30 more)

### Community 14 - "StatelessWidget"
Cohesion: 0.05
Nodes (39): Codefeld, Aufklapp, Auftritt, Auswahl, Avatar, Balken, Bild, Bildkachel (+31 more)

### Community 15 - "seerr.dart"
Cohesion: 0.06
Nodes (30): adopt, _ago, check, _cookie, detail, _finish, _list, loggedIn (+22 more)

### Community 16 - "StatefulWidget"
Cohesion: 0.08
Nodes (33): GeraeteListe, _GeraeteListeState, KontenSeite, _KontenSeiteState, LizenzenSeite, _LizenzenSeiteState, _Quellen, _QuellenState (+25 more)

### Community 18 - "store.dart"
Cohesion: 0.10
Nodes (13): deviceId, init, json, _mobile, prefs, randomBytes, randomId, _rnd (+5 more)

### Community 19 - "kacheln.dart"
Cohesion: 0.06
Nodes (22): Media, auf, Bildzeile, build, da, ersatz, Gesehen, hoehe (+14 more)

### Community 20 - "detail.dart"
Cohesion: 0.06
Nodes (30): Source, build, createState, _da, _datei, _dateiinfo, DetailSeite, _DetailSeiteState (+22 more)

### Community 21 - "package:cupertino_ui/cupertino_ui.dart"
Cohesion: 0.08
Nodes (15): AnfragenSeite, build, _st, _stufe, build, DownloadListe, loeschen, nurFertige (+7 more)

### Community 22 - "native.dart"
Cohesion: 0.06
Nodes (28): airplay, audio, autoPip, brightness, build, _caps, close, da (+20 more)

### Community 23 - "entdecken.dart"
Cohesion: 0.08
Nodes (24): _art, _b, build, _c, createState, _da, dispose, EntdeckenSeite (+16 more)

### Community 24 - "shell.dart"
Cohesion: 0.06
Nodes (27): _bau, build, builder, children, controller, createState, dispose, hoehe (+19 more)

### Community 25 - "_"
Cohesion: 0.06
Nodes (33): _Innen, _, a, avatare, bildglas, build, child, dark (+25 more)

### Community 26 - "tv_crypto.dart"
Cohesion: 0.07
Nodes (23): _bytes, _curve, _d, derive, hmac, _int, join, _key (+15 more)

### Community 27 - "abspielen.dart"
Cohesion: 0.08
Nodes (21): abspielen, airplayGewaehlt, anfrageBlatt, build, chromecast, createState, diesesGeraet, _ersetze (+13 more)

### Community 28 - "mediathek.dart"
Cohesion: 0.07
Nodes (24): _anzahl, build, children, createState, dispose, _f, _fehler, initState (+16 more)

### Community 29 - "notify.dart"
Cohesion: 0.10
Nodes (11): ask, _aufgabe, check, _da, hintergrund, init, Notify, _p (+3 more)

### Community 30 - "main.dart"
Cohesion: 0.10
Nodes (12): build, createState, didChangeAppLifecycleState, didChangeMetrics, didChangePlatformBrightness, didPushRouteInformation, initState, _link (+4 more)

### Community 31 - "Glasrand"
Cohesion: 0.13
Nodes (6): durchlassen(), Flaeche, Glasrand, Box, Verlauf, .layerClass

### Community 32 - "einstellungen.dart"
Cohesion: 0.11
Nodes (15): alle, build, createState, DownloadsEinstellen, EinstellungenSeite, initState, _jf, MitteilungenListe (+7 more)

### Community 33 - "wege.dart"
Cohesion: 0.10
Nodes (16): ausrichten, aussen, didPop, didPush, didRemove, didReplace, innen, mediathekTeil (+8 more)

### Community 34 - "discovery.dart"
Cohesion: 0.12
Nodes (11): _all, attrs, _d, Found, host, port, restart, start (+3 more)

### Community 35 - "cast_test.dart"
Cohesion: 0.12
Nodes (13): _antwort, Empfaenger, gestartet, letzte, log, main, medien, s (+5 more)

### Community 37 - "feedback.yml"
Cohesion: 0.06
Nodes (31): name, runs-on, steps, timeout-minutes, concurrency, group, ASC_ISSUER_ID, ASC_KEY_ID (+23 more)

### Community 38 - "iPhone-App zu TestFlight"
Cohesion: 0.08
Nodes (23): Abspielen auf, Bauen, Download, Downloads, Fernbedienung, Funktionen, Inhalt, Jellydroid für iPhone und Android (+15 more)

### Community 39 - "integration_test/player_test.dart"
Cohesion: 0.12
Nodes (9): arten, fehler, main, oeffne, pos, server, stand, warte (+1 more)

### Community 42 - "icons.dart"
Cohesion: 0.12
Nodes (11): _bilder, build, color, fertig, has, Ic, name, _p (+3 more)

### Community 43 - "bool get"
Cohesion: 0.40
Nodes (3): datei, istIos, _wie

### Community 44 - "tippen.yml"
Cohesion: 0.12
Nodes (15): env, FLUTTER, name, runs-on, steps, timeout-minutes, jobs, ios (+7 more)

### Community 45 - "feedback.py"
Cohesion: 0.08
Nodes (22): apple(), b64(), bekannte(), geheim(), github(), hole(), kurz(), main() (+14 more)

### Community 47 - "ChangeNotifier"
Cohesion: 0.22
Nodes (8): App, Cast, Finder, Downloads, Tv, Update, TvApps, Play

### Community 48 - "AppDelegate"
Cohesion: 0.08
Nodes (4): AppDelegate, App, farbe(), Seite

### Community 49 - "analysis_options.yaml"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 51 - "CustomPainter"
Cohesion: 0.50
Nodes (3): _Ecken, _Punkte, _Bogen

### Community 52 - "liquid.dart"
Cohesion: 0.03
Nodes (56): _ansicht, art, _bilder, build, child, _codec, createState, cur (+48 more)

### Community 53 - "testflight.yml"
Cohesion: 0.07
Nodes (27): concurrency, group, defaults, run, env, APPLE_TEAM_ID, ASC_ISSUER_ID, ASC_KEY_ID (+19 more)

### Community 54 - "srt.dart"
Cohesion: 0.18
Nodes (8): at, end, parse, Srt, _tags, text, _time, Zeitzeile

### Community 55 - "pruefen.yml"
Cohesion: 0.17
Nodes (11): env, FLUTTER, jobs, pruefen, name, permissions, contents, if (+3 more)

### Community 56 - "iphone"
Cohesion: 0.22
Nodes (9): nur_bild, default, description, type, on, pull_request, workflow_dispatch, paths-ignore (+1 more)

### Community 59 - "package:flutter_test/flutter_test.dart"
Cohesion: 0.17
Nodes (4): main, hex, main, un

### Community 60 - "Player.swift"
Cohesion: 0.16
Nodes (9): AVFoundation, AVKit, Flutter, SceneDelegate, RunnerTests, MediaPlayer, Testing, UIKit (+1 more)

### Community 61 - "Glastaste"
Cohesion: 0.23
Nodes (4): Glastaste, Box, Schrift, symbol()

### Community 62 - "GlasFactory"
Cohesion: 0.14
Nodes (9): GlasFactory, Art, glas, glasrand, glasschalter, glastabs, glastaste, glaswahl (+1 more)

### Community 63 - "steps"
Cohesion: 0.39
Nodes (8): steps, steps, steps, if, name, run, timeout-minutes, uses

### Community 64 - "String"
Cohesion: 0.17
Nodes (6): CoreText, farbe(), Glasflaeche, Glasschalter, Glaswahl, Leer

### Community 66 - "package:cupertino_ui/cupertino_ui.dart"
Cohesion: 0.15
Nodes (3): huelle, main, main

### Community 75 - "android"
Cohesion: 0.29
Nodes (7): env, if, name, runs-on, timeout-minutes, ANDROID_AVD_HOME, android

### Community 76 - "ios"
Cohesion: 0.40
Nodes (5): if, name, runs-on, timeout-minutes, ios

### Community 79 - "List"
Cohesion: 0.12
Nodes (12): body, cleanUrl, code, cookies, enc, _http, HttpError, json (+4 more)

### Community 80 - "core/update.dart"
Cohesion: 0.07
Nodes (25): ab, _at, fehler, fertig, _gestartet, hoechste, kann, _latest (+17 more)

### Community 81 - "VideoView"
Cohesion: 0.17
Nodes (3): VideoView, .layerClass, .playerLayer

### Community 82 - "with"
Cohesion: 0.40
Nodes (5): with, distribution, java-version, name, path

### Community 84 - "iphone"
Cohesion: 0.50
Nodes (4): iphone, default, description, type

### Community 87 - "dart:async"
Cohesion: 0.11
Nodes (12): main, _nav, main, _an, Bildzeile2, build, i, main (+4 more)

### Community 88 - "concurrency"
Cohesion: 0.67
Nodes (3): concurrency, cancel-in-progress, group

### Community 89 - "Glastabs"
Cohesion: 0.23
Nodes (3): Glastabs, Leiste, waerme()

### Community 91 - "pages/update.dart"
Cohesion: 0.08
Nodes (23): _alle, _anmelden, build, createState, _da, dispose, _fehler, _feld (+15 more)

### Community 92 - "update_test.dart"
Cohesion: 0.20
Nodes (5): an, call, letzte, main, _Tv

### Community 94 - "_NativState"
Cohesion: 0.15
Nodes (12): Glasbild, _GlasbildState, _GlasrandState, GlasSchalter, _GlasSchalterState, GlasTabs, _GlasTabsState, GlasTaste (+4 more)

### Community 102 - "bilder.dart"
Cohesion: 0.08
Nodes (17): _anfrage, _bild, _datei, _fehlt, _film, _folgen, _folgenbild, _herbst (+9 more)

### Community 103 - "_ZeitgeberState"
Cohesion: 0.29
Nodes (6): Zeitgeber, _ZeitgeberState, Dreher, _DreherState, Liste, _ListeState

### Community 105 - "steps"
Cohesion: 0.10
Nodes (19): env, FLUTTER, name, runs-on, steps, timeout-minutes, jobs, ios (+11 more)

## Knowledge Gaps
- **1170 isolated node(s):** `CoreText`, `glas`, `glastaste`, `glastabs`, `glasschalter` (+1165 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1564 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **31 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Glastaste` connect `Glastaste` to `Glasrand`, `GlasFactory`, `String`, `Taste`, `Glastabs`?**
  _High betweenness centrality (0.084) - this node is a cross-community bridge._
- **What connects `CoreText`, `glas`, `glastaste` to the rest of the system?**
  _1170 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `bausteine.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.013422818791946308 - nodes in this community are weakly interconnected._
- **Why does `PlayerBridge` connect `PlayerBridge` to `Player.swift`, `GlasFactory`, `VideoView`, `.make`, `.handle`, `VideoView`, `Any`?**
  _High betweenness centrality (0.056) - this node is a cross-community bridge._
- **Should `tv.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.0273972602739726 - nodes in this community are weakly interconnected._
- **Why does `UIKit` connect `Player.swift` to `AppDelegate`, `String`?**
  _High betweenness centrality (0.020) - this node is a cross-community bridge._
- **Should `play.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.0273972602739726 - nodes in this community are weakly interconnected._