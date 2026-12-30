# Graph Report - jellydroid-app  (2026-12-30)

## Corpus Check
- 62 files · ~46,967 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 41 file(s) not represented in the graph (top: .xml 12, .ttf 6, (none) 5)
- WARNING: 41 of 125 files seen (33%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 1768 nodes · 2384 edges · 84 communities (49 shown, 35 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS · INFERRED: 5 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `abbd5c04`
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
- dart:async
- iPhone-App zu TestFlight
- integration_test/player_test.dart
- MainActivity
- icons.dart
- dart:io
- tv_crypto_test.dart
- server.py
- .build
- ChangeNotifier
- _ZeitgeberState
- analysis_options.yaml
- CustomPainter
- testflight.yml
- srt.dart
- pruefen.yml
- _Oval
- AnmeldeForm
- EinrichtenSeite
- ScanSeite
- _TvWahl
- ../ui/bausteine.dart
- GlasFactory
- VideoView
- package:cupertino_ui/cupertino_ui.dart
- LaeuftSeite
- _Blattweg
- _JellydroidState
- _Laut
- _Wiederhole
- _SeerrPasswort
- AppDelegate
- bool get
- Wischfeld

## God Nodes (most connected - your core abstractions)
1. `PlayerBridge` - 43 edges
2. `_` - 35 edges
3. `PlayerBridge` - 34 edges
4. `dependencies` - 17 edges
5. `VideoView` - 9 edges
6. `GlasFactory` - 8 edges
7. `VideoHost` - 8 edges
8. `MainActivity` - 8 edges
9. `steps` - 7 edges
10. `steps` - 7 edges

## Surprising Connections (you probably didn't know these)
- `MainActivity` --references--> `PlayerBridge`  [EXTRACTED]
  android/app/src/main/kotlin/de/jellydroid/app/MainActivity.kt → android/app/src/main/kotlin/de/jellydroid/app/PlayerBridge.kt

## Import Cycles
- None detected.

## Communities (84 total, 35 thin omitted)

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
Nodes (53): Pairing, _art, _b, benutzer, _bisVerbunden, build, _busy, _c (+45 more)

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
Cohesion: 0.06
Nodes (35): AnmeldenSeite, Codefeld, _Fund, _Mosaik, _Schritte, Aufklapp, Auftritt, Auswahl (+27 more)

### Community 15 - "seerr.dart"
Cohesion: 0.06
Nodes (31): Media, adopt, _ago, check, _cookie, detail, _finish, _list (+23 more)

### Community 16 - "State"
Cohesion: 0.09
Nodes (32): GeraeteListe, _GeraeteListeState, DetailSeite, _DetailSeiteState, KontenSeite, _KontenSeiteState, LizenzenSeite, _LizenzenSeiteState (+24 more)

### Community 18 - "store.dart"
Cohesion: 0.10
Nodes (13): deviceId, init, json, _mobile, prefs, randomBytes, randomId, _rnd (+5 more)

### Community 19 - "kacheln.dart"
Cohesion: 0.04
Nodes (33): body, cleanUrl, code, cookies, enc, _http, HttpError, json (+25 more)

### Community 20 - "detail.dart"
Cohesion: 0.06
Nodes (27): Source, build, createState, _datei, _dateiinfo, _dienst, dispose, _fehlt (+19 more)

### Community 21 - "package:cupertino_ui/cupertino_ui.dart"
Cohesion: 0.11
Nodes (11): build, DownloadListe, loeschen, nurFertige, Speicher, _tu, build, Hinweis (+3 more)

### Community 22 - "native.dart"
Cohesion: 0.06
Nodes (30): airplay, audio, autoPip, brightness, build, _caps, close, da (+22 more)

### Community 23 - "entdecken.dart"
Cohesion: 0.08
Nodes (24): _art, _b, build, _c, createState, _da, dispose, EntdeckenSeite (+16 more)

### Community 24 - "shell.dart"
Cohesion: 0.07
Nodes (23): _bau, _blass, build, builder, children, controller, createState, dispose (+15 more)

### Community 25 - "_"
Cohesion: 0.06
Nodes (30): _, a, avatare, bildglas, build, child, dark, Design (+22 more)

### Community 26 - "tv_crypto.dart"
Cohesion: 0.07
Nodes (23): _bytes, _curve, _d, derive, hmac, _int, join, _key (+15 more)

### Community 27 - "abspielen.dart"
Cohesion: 0.08
Nodes (18): abspielen, anfrageBlatt, build, chromecast, createState, diesesGeraet, _ersetze, geraeteBlatt (+10 more)

### Community 28 - "mediathek.dart"
Cohesion: 0.08
Nodes (20): _anzahl, build, children, createState, dispose, _f, _fehler, initState (+12 more)

### Community 29 - "notify.dart"
Cohesion: 0.09
Nodes (11): ask, _aufgabe, check, _da, hintergrund, init, Notify, _p (+3 more)

### Community 30 - "main.dart"
Cohesion: 0.10
Nodes (11): build, createState, didChangeAppLifecycleState, didChangePlatformBrightness, didPushRouteInformation, initState, _link, main (+3 more)

### Community 31 - "AppDelegate"
Cohesion: 0.16
Nodes (9): AVFoundation, AVKit, Flutter, SceneDelegate, RunnerTests, MediaPlayer, Testing, UIKit (+1 more)

### Community 32 - "einstellungen.dart"
Cohesion: 0.10
Nodes (15): alle, build, createState, DownloadsEinstellen, EinstellungenSeite, initState, _jf, MitteilungenListe (+7 more)

### Community 33 - "wege.dart"
Cohesion: 0.10
Nodes (15): aussen, didPop, didPush, didRemove, didReplace, innen, mediathekTeil, name (+7 more)

### Community 34 - "discovery.dart"
Cohesion: 0.11
Nodes (11): _all, attrs, _d, Found, host, port, restart, start (+3 more)

### Community 35 - "cast_test.dart"
Cohesion: 0.11
Nodes (13): _antwort, Empfaenger, gestartet, letzte, log, main, medien, s (+5 more)

### Community 38 - "iPhone-App zu TestFlight"
Cohesion: 0.14
Nodes (12): Bauen, Jellydroid für iPhone und Android, Lizenz, 1. App-ID anlegen, 2. App in App Store Connect anlegen, 3. API-Schlüssel, 4. Secrets eintragen, 5. Hochladen (+4 more)

### Community 39 - "integration_test/player_test.dart"
Cohesion: 0.15
Nodes (8): arten, fehler, main, oeffne, pos, server, stand, warte

### Community 42 - "icons.dart"
Cohesion: 0.18
Nodes (7): build, color, has, Ic, name, _p, size

### Community 44 - "tv_crypto_test.dart"
Cohesion: 0.22
Nodes (3): hex, main, un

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
Cohesion: 0.05
Nodes (43): env, name, runs-on, steps, timeout-minutes, concurrency, cancel-in-progress, group (+35 more)

### Community 63 - "../ui/bausteine.dart"
Cohesion: 0.22
Nodes (4): AnfragenSeite, build, _st, _stufe

### Community 64 - "GlasFactory"
Cohesion: 0.11
Nodes (4): GlasFactory, .da, Glasflaeche, VideoFactory

### Community 65 - "VideoView"
Cohesion: 0.14
Nodes (4): VideoHost, VideoView, .layerClass, .playerLayer

### Community 82 - "bool get"
Cohesion: 0.40
Nodes (3): datei, istIos, _wie

## Knowledge Gaps
- **1000 isolated node(s):** `workmanager_apple`, `.da`, `AVFoundation`, `AVKit`, `MediaPlayer` (+995 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1298 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **35 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `_` connect `_` to `../ui/bausteine.dart`, `package:cupertino_ui/cupertino_ui.dart`?**
  _High betweenness centrality (0.013) - this node is a cross-community bridge._
- **What connects `workmanager_apple`, `.da`, `AVFoundation` to the rest of the system?**
  _1000 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `bausteine.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.015503875968992248 - nodes in this community are weakly interconnected._
- **Why does `Media` connect `seerr.dart` to `play.dart`, `models.dart`, `core/downloads.dart`, `kacheln.dart`, `detail.dart`, `mediathek.dart`?**
  _High betweenness centrality (0.005) - this node is a cross-community bridge._
- **Should `tv.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.02702702702702703 - nodes in this community are weakly interconnected._
- **Why does `PlayerBridge` connect `PlayerBridge` to `AppDelegate`, `GlasFactory`, `VideoView`, `.handle`, `.pictureInPictureController`?**
  _High betweenness centrality (0.003) - this node is a cross-community bridge._
- **Should `play.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.0273972602739726 - nodes in this community are weakly interconnected._