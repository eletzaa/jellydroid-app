# Graph Report - jellydroid-app  (2026-12-30)

## Corpus Check
- 70 files · ~55,247 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 41 file(s) not represented in the graph (top: .xml 12, .ttf 6, (none) 5)
- WARNING: 41 of 133 files seen (31%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 2059 nodes · 2919 edges · 94 communities (65 shown, 29 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS · INFERRED: 13 edges (avg confidence: 0.8)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `b5fb9e01`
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
- tv_crypto_test.dart
- feedback.py
- .build
- ChangeNotifier
- _ZeitgeberState
- analysis_options.yaml
- CustomPainter
- liquid.dart
- testflight.yml
- srt.dart
- pruefen.yml
- iphone
- _Oval
- Glas.swift
- AppDelegate
- Glastaste
- GlasFactory
- steps
- String
- VideoView
- package:cupertino_ui/cupertino_ui.dart
- _NativState
- _Blattweg
- android
- ios
- VideoView
- dart:io
- with
- iphone
- testfilme.sh script
- Taste
- dart:async
- concurrency
- LaeuftSeite
- GlasTabs

## God Nodes (most connected - your core abstractions)
1. `PlayerBridge` - 47 edges
2. `_` - 36 edges
3. `PlayerBridge` - 34 edges
4. `Glastaste` - 18 edges
5. `dependencies` - 17 edges
6. `Glasrand` - 16 edges
7. `GlasFactory` - 11 edges
8. `signieren()` - 11 edges
9. `Art` - 10 edges
10. `Glastabs` - 10 edges

## Surprising Connections (you probably didn't know these)
- `MainActivity` --references--> `PlayerBridge`  [EXTRACTED]
  android/app/src/main/kotlin/de/jellydroid/app/MainActivity.kt → android/app/src/main/kotlin/de/jellydroid/app/PlayerBridge.kt

## Import Cycles
- None detected.

## Communities (94 total, 29 thin omitted)

### Community 0 - "bausteine.dart"
Cohesion: 0.01
Nodes (113): _a, abstand, action, actions, adresse, align, _an, back (+105 more)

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
Nodes (57): Pairing, AnmeldenSeite, _art, _b, benutzer, _bisVerbunden, build, _busy (+49 more)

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
Nodes (53): a, _alleApps, _an, AppKachel, AppReihe, banner, build, c (+45 more)

### Community 12 - "player.dart"
Cohesion: 0.05
Nodes (40): _bau, _bleibt, build, _c, createState, dispose, _einstellungen, _feld (+32 more)

### Community 13 - "dependencies"
Cohesion: 0.05
Nodes (38): dependencies, background_downloader, bonsoir, cached_network_image, connectivity_plus, cupertino_ui, flutter, flutter_local_notifications (+30 more)

### Community 14 - "StatelessWidget"
Cohesion: 0.05
Nodes (39): _Fund, _Schritte, Aufklapp, Auftritt, Auswahl, Avatar, Balken, Bild (+31 more)

### Community 15 - "seerr.dart"
Cohesion: 0.06
Nodes (30): adopt, _ago, check, _cookie, detail, _finish, _list, loggedIn (+22 more)

### Community 16 - "State"
Cohesion: 0.07
Nodes (37): Jellydroid, _JellydroidState, GeraeteListe, _GeraeteListeState, DetailSeite, _DetailSeiteState, AnmeldeForm, _AnmeldeFormState (+29 more)

### Community 18 - "store.dart"
Cohesion: 0.10
Nodes (13): deviceId, init, json, _mobile, prefs, randomBytes, randomId, _rnd (+5 more)

### Community 19 - "kacheln.dart"
Cohesion: 0.04
Nodes (34): Media, body, cleanUrl, code, cookies, enc, _http, HttpError (+26 more)

### Community 20 - "detail.dart"
Cohesion: 0.06
Nodes (28): Source, build, createState, _da, _datei, _dateiinfo, _dienst, dispose (+20 more)

### Community 21 - "package:cupertino_ui/cupertino_ui.dart"
Cohesion: 0.09
Nodes (15): AnfragenSeite, build, _st, _stufe, build, DownloadListe, loeschen, nurFertige (+7 more)

### Community 22 - "native.dart"
Cohesion: 0.06
Nodes (28): airplay, audio, autoPip, brightness, build, _caps, close, da (+20 more)

### Community 23 - "entdecken.dart"
Cohesion: 0.08
Nodes (24): _art, _b, build, _c, createState, _da, dispose, EntdeckenSeite (+16 more)

### Community 24 - "shell.dart"
Cohesion: 0.06
Nodes (29): _bau, build, builder, children, controller, createState, dispose, hoehe (+21 more)

### Community 25 - "_"
Cohesion: 0.06
Nodes (31): _, a, avatare, bildglas, build, child, dark, Design (+23 more)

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
Cohesion: 0.12
Nodes (6): durchlassen(), Flaeche, Glasrand, Box, Verlauf, .layerClass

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
Cohesion: 0.17
Nodes (8): arten, fehler, main, oeffne, pos, server, stand, warte

### Community 42 - "icons.dart"
Cohesion: 0.12
Nodes (11): _bilder, build, color, fertig, has, Ic, name, _p (+3 more)

### Community 43 - "bool get"
Cohesion: 0.40
Nodes (3): datei, istIos, _wie

### Community 44 - "tv_crypto_test.dart"
Cohesion: 0.25
Nodes (3): hex, main, un

### Community 45 - "feedback.py"
Cohesion: 0.09
Nodes (21): ablegen(), apple(), b64(), bekannte(), github(), hole(), kurz(), main() (+13 more)

### Community 47 - "ChangeNotifier"
Cohesion: 0.25
Nodes (7): App, Cast, Finder, Downloads, Tv, TvApps, Play

### Community 48 - "_ZeitgeberState"
Cohesion: 0.40
Nodes (4): Dreher, _DreherState, Liste, _ListeState

### Community 49 - "analysis_options.yaml"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 51 - "CustomPainter"
Cohesion: 0.50
Nodes (3): _Ecken, _Punkte, _Bogen

### Community 52 - "liquid.dart"
Cohesion: 0.04
Nodes (40): art, _bilder, build, child, _codec, createState, cur, deckung (+32 more)

### Community 53 - "testflight.yml"
Cohesion: 0.06
Nodes (30): concurrency, group, defaults, run, env, APPLE_TEAM_ID, ASC_ISSUER_ID, ASC_KEY_ID (+22 more)

### Community 54 - "srt.dart"
Cohesion: 0.18
Nodes (8): at, end, parse, Srt, _tags, text, _time, Zeitzeile

### Community 55 - "pruefen.yml"
Cohesion: 0.17
Nodes (11): env, FLUTTER, jobs, pruefen, name, permissions, contents, if (+3 more)

### Community 56 - "iphone"
Cohesion: 0.22
Nodes (9): nur_bild, default, description, type, on, pull_request, workflow_dispatch, paths-ignore (+1 more)

### Community 59 - "Glas.swift"
Cohesion: 0.21
Nodes (6): CoreText, Glasflaeche, Glasschalter, Glastabs, Glaswahl, Leer

### Community 60 - "AppDelegate"
Cohesion: 0.06
Nodes (10): Flutter, AppDelegate, SceneDelegate, RunnerTests, Testing, App, farbe(), Seite (+2 more)

### Community 61 - "Glastaste"
Cohesion: 0.18
Nodes (4): Glastaste, Box, Schrift, symbol()

### Community 62 - "GlasFactory"
Cohesion: 0.15
Nodes (9): GlasFactory, Art, glas, glasrand, glasschalter, glastabs, glastaste, glaswahl (+1 more)

### Community 63 - "steps"
Cohesion: 0.39
Nodes (8): steps, steps, steps, if, name, run, timeout-minutes, uses

### Community 65 - "VideoView"
Cohesion: 0.19
Nodes (5): AVFoundation, AVKit, VideoFactory, VideoHost, MediaPlayer

### Community 66 - "package:cupertino_ui/cupertino_ui.dart"
Cohesion: 0.15
Nodes (3): huelle, main, main

### Community 67 - "_NativState"
Cohesion: 0.18
Nodes (10): Glasbild, _GlasbildState, _GlasrandState, GlasSchalter, _GlasSchalterState, GlasTaste, _GlasTasteState, GlasWahl (+2 more)

### Community 75 - "android"
Cohesion: 0.29
Nodes (7): env, if, name, runs-on, timeout-minutes, ANDROID_AVD_HOME, android

### Community 76 - "ios"
Cohesion: 0.40
Nodes (5): if, name, runs-on, timeout-minutes, ios

### Community 79 - "VideoView"
Cohesion: 0.22
Nodes (3): VideoView, .layerClass, .playerLayer

### Community 82 - "with"
Cohesion: 0.40
Nodes (5): with, distribution, java-version, name, path

### Community 84 - "iphone"
Cohesion: 0.50
Nodes (4): iphone, default, description, type

### Community 87 - "dart:async"
Cohesion: 0.24
Nodes (3): main, _nav, main

### Community 88 - "concurrency"
Cohesion: 0.67
Nodes (3): concurrency, cancel-in-progress, group

## Knowledge Gaps
- **1078 isolated node(s):** `CoreText`, `glas`, `glastaste`, `glastabs`, `glasschalter` (+1073 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1434 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **29 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Glastaste` connect `Glastaste` to `Glasrand`, `Glas.swift`, `String`, `Taste`?**
  _High betweenness centrality (0.090) - this node is a cross-community bridge._
- **What connects `CoreText`, `glas`, `glastaste` to the rest of the system?**
  _1078 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `bausteine.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.013513513513513514 - nodes in this community are weakly interconnected._
- **Why does `PlayerBridge` connect `PlayerBridge` to `Glas.swift`, `VideoView`, `.make`, `.handle`, `VideoView`, `VideoView`, `Any`?**
  _High betweenness centrality (0.049) - this node is a cross-community bridge._
- **Should `tv.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.02702702702702703 - nodes in this community are weakly interconnected._
- **Should `play.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.0273972602739726 - nodes in this community are weakly interconnected._
- **Should `PlayerBridge` be split into smaller, more focused modules?**
  _Cohesion score 0.12318840579710146 - nodes in this community are weakly interconnected._