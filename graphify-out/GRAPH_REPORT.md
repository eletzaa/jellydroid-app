# Graph Report - jellydroid-app  (2026-12-31)

## Corpus Check
- 118 files · ~112,058 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 31 file(s) not represented in the graph (top: .xml 12, .ttf 6, (none) 4)

## Summary
- 3726 nodes · 7144 edges · 164 communities (117 shown, 47 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 786 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `0f108f83`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- components.dart
- tv.dart
- play.dart
- Spieler
- models.dart
- setup.dart
- app.dart
- jellyfin.dart
- cast.dart
- now_playing.dart
- core/downloads.dart
- pages/tv.dart
- player.dart
- dependencies
- discover.dart
- seerr.dart
- View
- notify.dart
- tiles.dart
- detail.dart
- settings.dart
- native.dart
- StatelessWidget
- shell.dart
- _
- tv_crypto.dart
- start_playback.dart
- library.dart
- Serienladen
- Rund
- Glas.swift
- Lader
- routes.dart
- discovery.dart
- cast_test.dart
- PlayerBridge
- feedback.yml
- iPhone-App zu TestFlight
- Downloads
- Finder
- MainActivity
- VideoView
- Bilder
- Play
- sign.py
- .build
- Jellyfin
- Media
- analysis_options.yaml
- Seite
- liquid.dart
- testflight.yml
- Kasten
- pruefen.yml
- nur_iphone
- Modelle.swift
- Fern
- _HitFilter
- Ic
- integration_test/player_test.dart
- Cast
- steps
- .sortierung
- Spieler.swift
- package:cupertino_ui/cupertino_ui.dart
- _RenderHitFilter
- Wege
- android
- ios
- icons.dart
- .stoss
- List
- core/update.dart
- J
- with
- View
- Einstellungen.swift
- _NativeState
- View
- Ziel
- Farben
- pages/update.dart
- Store
- .state
- update_test.dart
- randvergleich.swift
- ChangeNotifier
- Seerr
- Demo
- DetailSeite
- Data
- AppModell
- bool get
- Klappe
- String
- FunktionenSeite
- Hoechstens
- .body
- SpielerTests
- store.dart
- .richteEin
- Knopf
- TvPlayer
- Foundation
- demo.py
- feedback.py
- .zeile
- String
- Einrichtung
- Notify
- Fenster
- .application
- SceneDelegate
- Wurzelrahmen
- TvWahl
- Sicht
- testflight.yml
- Einrichten.swift
- .application
- Dicke
- iosTest
- .init
- Meldungen
- Ereignis
- TvApp
- .melde
- KernTests
- TvLink
- pruefen
- H
- _OvalTransform
- _SheetRoute
- _GlassButtonBody
- _PressGrow
- srt.dart
- Farben.swift
- .at
- Schrift
- iosPaket

## God Nodes (most connected - your core abstractions)
1. `J` - 59 edges
2. `Jellyfin` - 57 edges
3. `Play` - 55 edges
4. `Spieler` - 54 edges
5. `Media` - 50 edges
6. `Fern` - 43 edges
7. `Tv` - 42 edges
8. `EdgeInsets` - 38 edges
9. `_` - 37 edges
10. `Knopf` - 37 edges

## Surprising Connections (you probably didn't know these)
- `.volume` --references--> `Tv`  [INFERRED]
  iphone/Jellydroid/Seiten/Laeuft.swift → iphone/Jellydroid/Kern/Fernseher.swift
- `.body` --calls--> `Rund`  [INFERRED]
  iphone/Jellydroid/Seiten/Detail.swift → iphone/Jellydroid/UI/Knoepfe.swift
- `.body` --calls--> `Rund`  [INFERRED]
  iphone/Jellydroid/Seiten/Laeuft.swift → iphone/Jellydroid/UI/Knoepfe.swift
- `.treffer` --references--> `Media`  [INFERRED]
  iphone/Jellydroid/Seiten/Entdecken.swift → iphone/Jellydroid/Kern/Modelle.swift
- `.body` --calls--> `Druck`  [INFERRED]
  iphone/Jellydroid/UI/Seite.swift → iphone/Jellydroid/UI/Glas.swift

## Import Cycles
- None detected.

## Communities (164 total, 47 thin omitted)

### Community 0 - "components.dart"
Cohesion: 0.01
Nodes (122): _a, action, actions, address, align, alignLeft, arrow, back (+114 more)

### Community 1 - "tv.dart"
Cohesion: 0.03
Nodes (66): active, adopt, allKeys, at, audio, call, close, cmd (+58 more)

### Community 2 - "play.dart"
Cohesion: 0.03
Nodes (68): active, airplay, airplayName, _apply, aspect, at, audios, _castState (+60 more)

### Community 3 - "Spieler"
Cohesion: 0.11
Nodes (4): Spieler, .helligkeit, .lautstaerke, .window

### Community 4 - "models.dart"
Cohesion: 0.03
Nodes (55): channels, childCount, clock, codec, contains, end, episodes, external (+47 more)

### Community 5 - "setup.dart"
Cohesion: 0.03
Nodes (68): accountsFromTv, _b, _back, _below, _body, build, _busy, _c (+60 more)

### Community 6 - "app.dart"
Cohesion: 0.04
Nodes (46): audioLanguages, _b, bitrates, changed, design, discover, downloadQualities, _due (+38 more)

### Community 7 - "jellyfin.dart"
Cohesion: 0.04
Nodes (53): appVersion, auth, boxItems, byGenre, continueWatching, _device, episodes, _fields (+45 more)

### Community 8 - "cast.dart"
Cohesion: 0.04
Nodes (45): active, _again, _app, _ask, _at, _buf, CastFrame, _clear (+37 more)

### Community 9 - "now_playing.dart"
Cohesion: 0.04
Nodes (47): audio, blurry, build, createState, current, deviceName, dispose, _dragging (+39 more)

### Community 10 - "core/downloads.dart"
Cohesion: 0.04
Nodes (52): add, addAll, after, bitrate, _dir, done, Download, estimate (+44 more)

### Community 11 - "pages/tv.dart"
Cohesion: 0.03
Nodes (82): Jellydroid, _JellydroidState, _Corners, a, action, AppRow, AppTile, banner (+74 more)

### Community 12 - "player.dart"
Cohesion: 0.05
Nodes (40): _adjust, _bar, _beginAdjust, _brightness, build, _c, _close, createState (+32 more)

### Community 13 - "dependencies"
Cohesion: 0.05
Nodes (38): dependencies, background_downloader, bonsoir, cached_network_image, connectivity_plus, cupertino_ui, flutter, flutter_local_notifications (+30 more)

### Community 14 - "discover.dart"
Cohesion: 0.05
Nodes (34): _b, build, _c, createState, DiscoverPage, _DiscoverPageState, dispose, _f (+26 more)

### Community 15 - "seerr.dart"
Cohesion: 0.06
Nodes (30): adopt, _ago, check, _cookie, detail, _finish, _list, loggedIn (+22 more)

### Community 16 - "View"
Cohesion: 0.10
Nodes (17): AlleApps, .body, AppKachel, AppReihe, .body, FernseherSeite, .steuerung, Kacheltaste (+9 more)

### Community 18 - "notify.dart"
Cohesion: 0.10
Nodes (11): ask, backgroundMain, check, init, Notify, _p, plan, setup (+3 more)

### Community 19 - "tiles.dart"
Cohesion: 0.06
Nodes (22): available, below, build, checked, current, fallback, heightOf, HeroImage (+14 more)

### Community 20 - "detail.dart"
Cohesion: 0.06
Nodes (33): _Action, _audioIndex, build, createState, DetailPage, _DetailPageState, dispose, _episode (+25 more)

### Community 21 - "settings.dart"
Cohesion: 0.04
Nodes (36): build, createState, didChangeAppLifecycleState, didChangeMetrics, didChangePlatformBrightness, didPushRouteInformation, initState, _link (+28 more)

### Community 22 - "native.dart"
Cohesion: 0.06
Nodes (28): airplay, audio, autoPip, available, brightness, build, _caps, close (+20 more)

### Community 23 - "StatelessWidget"
Cohesion: 0.05
Nodes (41): Avatar, BarGlass, Block, CharacterKey, CheckMark, ChevronCircle, Chip, ConnectionStatus (+33 more)

### Community 24 - "shell.dart"
Cohesion: 0.06
Nodes (28): BottomBar, _bottomInset, build, builder, children, controller, createState, dispose (+20 more)

### Community 25 - "_"
Cohesion: 0.05
Nodes (34): _InnerRadius, _GroupScope, _, a, avatars, build, child, colors (+26 more)

### Community 26 - "tv_crypto.dart"
Cohesion: 0.07
Nodes (23): _bytes, _curve, _d, derive, hmac, _int, join, _key (+15 more)

### Community 27 - "start_playback.dart"
Cohesion: 0.06
Nodes (28): FullScreenRoute, airplaySelected, build, chromecast, continueHere, createState, DeviceButton, DeviceList (+20 more)

### Community 28 - "library.dart"
Cohesion: 0.08
Nodes (24): build, _check, children, CollectionPage, _CollectionPageState, createState, dispose, _error (+16 more)

### Community 29 - "Serienladen"
Cohesion: 0.19
Nodes (13): ladeBlatt(), Ladeblatt, naechsteFolgen(), serienLadeBlatt(), Serienladen, .arten, .drei, .ganze (+5 more)

### Community 30 - "Rund"
Cohesion: 0.32
Nodes (7): Chip, Chips, .body, Rund, Suchknopf, Umschalter, Zeichentaste

### Community 31 - "Glas.swift"
Cohesion: 0.05
Nodes (24): Beschriftet, .body, Druckstil, EnvironmentValues, .aufGlas, Glasart, bild, knopf (+16 more)

### Community 33 - "routes.dart"
Cohesion: 0.08
Nodes (18): barrierColor, currentTab, didPop, didPush, didRemove, didReplace, fullScreen, FullScreenObserver (+10 more)

### Community 34 - "discovery.dart"
Cohesion: 0.12
Nodes (11): _all, attrs, _d, Found, host, port, restart, start (+3 more)

### Community 35 - "cast_test.dart"
Cohesion: 0.08
Nodes (16): FakeReceiver, last, log, main, mediaStatus, playerState, _reply, s (+8 more)

### Community 37 - "feedback.yml"
Cohesion: 0.06
Nodes (31): concurrency, group, ASC_ISSUER_ID, ASC_KEY_ID, ASC_KEY_P8, GH_TOKEN, PUBLIC_KEY, name (+23 more)

### Community 38 - "iPhone-App zu TestFlight"
Cohesion: 0.08
Nodes (23): Abspielen auf, Bauen, Download, Downloads, Fernbedienung, Funktionen, Inhalt, Jellydroid für iPhone und Android (+15 more)

### Community 39 - "Downloads"
Cohesion: 0.13
Nodes (9): Download, .got, .id, .json, Downloads, .used, Track, .isImage (+1 more)

### Community 40 - "Finder"
Cohesion: 0.13
Nodes (4): .devices, Finder, .found, Found

### Community 42 - "VideoView"
Cohesion: 0.25
Nodes (3): VideoView, .layerClass, .playerLayer

### Community 43 - "Bilder"
Cohesion: 0.24
Nodes (5): Bild, .body, Bilder, .body, Color

### Community 44 - "Play"
Cohesion: 0.10
Nodes (5): Play, .active, .far, .inOutro, profil()

### Community 45 - "sign.py"
Cohesion: 0.22
Nodes (8): api(), b64(), cleanup(), make_token(), remember(), run(), sign(), sign_code()

### Community 47 - "Jellyfin"
Cohesion: 0.10
Nodes (7): Jellyfin, .extra, .headers, .loggedIn, .u, enc(), Fehler

### Community 48 - "Media"
Cohesion: 0.10
Nodes (15): Media, .inLibrary, .isEpisode, .isSeerr, .isSeries, .json, .kind, .label (+7 more)

### Community 49 - "analysis_options.yaml"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 51 - "Seite"
Cohesion: 0.07
Nodes (39): oeffneMitteilung(), seite(), zeigeDetail(), zuReiter(), GeraeteKnopf, .besetzung, .body, AnmeldenSeite (+31 more)

### Community 52 - "liquid.dart"
Cohesion: 0.02
Nodes (78): _add, _below, build, _buttonById, _buttons, _canShow, _channel, _check (+70 more)

### Community 53 - "testflight.yml"
Cohesion: 0.13
Nodes (15): APPLE_TEAM_ID, ASC_ISSUER_ID, ASC_KEY_ID, ASC_KEY_P8, jobs, testflight, env, if (+7 more)

### Community 54 - "Kasten"
Cohesion: 0.13
Nodes (24): .body, .body, TvEinstellungen, .body, .body, .einstellungen, Auswahl, .body (+16 more)

### Community 55 - "pruefen.yml"
Cohesion: 0.17
Nodes (11): concurrency, cancel-in-progress, group, env, FLUTTER, jobs, name, permissions (+3 more)

### Community 56 - "nur_iphone"
Cohesion: 0.15
Nodes (13): nur_iphone, test, default, description, type, on, pull_request, workflow_dispatch (+5 more)

### Community 57 - "Modelle.swift"
Cohesion: 0.18
Nodes (10): clock(), gigabytes(), Person, SeerrSeason, Segment, Source, .resolution, Trickplay (+2 more)

### Community 58 - "Fern"
Cohesion: 0.08
Nodes (22): Fern, .art, .audio, .audios, .dur, .fehler, .ferner, .folge (+14 more)

### Community 60 - "Ic"
Cohesion: 0.09
Nodes (21): .body, .body, .hudbild, Druck, Glasknopf, .body, .body, .body (+13 more)

### Community 61 - "integration_test/player_test.dart"
Cohesion: 0.12
Nodes (9): error, kinds, main, open, pos, server, state, waitFor (+1 more)

### Community 62 - "Cast"
Cohesion: 0.07
Nodes (14): Update, .fehler, .installed, .kann, .neu, .offen, .phase, .prozent (+6 more)

### Community 63 - "steps"
Cohesion: 0.27
Nodes (13): steps, TEIL, TEST, steps, steps, steps, steps, env (+5 more)

### Community 64 - ".sortierung"
Cohesion: 0.18
Nodes (9): Huelle, .body, AnfragenSeite, .body, MediathekSeite, .soll, SammlungSeite, Sortieren (+1 more)

### Community 65 - "Spieler.swift"
Cohesion: 0.29
Nodes (5): AVFoundation, AVKit, Videobild, Box, MediaPlayer

### Community 66 - "package:cupertino_ui/cupertino_ui.dart"
Cohesion: 0.09
Nodes (9): main, main, main, main, wrap, main, episode, main (+1 more)

### Community 68 - "Wege"
Cohesion: 0.18
Nodes (9): ausrichten(), Vollbild, koppeln, laeuft, player, Wege, .blatt, Rollwunsch (+1 more)

### Community 75 - "android"
Cohesion: 0.29
Nodes (7): env, if, name, runs-on, timeout-minutes, ANDROID_AVD_HOME, android

### Community 76 - "ios"
Cohesion: 0.29
Nodes (7): if, name, outputs, runs-on, timeout-minutes, ios, teile

### Community 77 - "icons.dart"
Cohesion: 0.12
Nodes (11): build, cachedPng, color, has, Ic, _images, name, _p (+3 more)

### Community 79 - "List"
Cohesion: 0.12
Nodes (12): body, cleanUrl, code, cookies, enc, _http, HttpError, json (+4 more)

### Community 80 - "core/update.dart"
Cohesion: 0.07
Nodes (25): _at, check, _checking, compare, error, featuresBetween, finished, install (+17 more)

### Community 81 - "J"
Cohesion: 0.09
Nodes (21): .markedMissing, andereArt(), cleanUrl(), FalscherServer, HttpError, J, .bool, .da (+13 more)

### Community 82 - "with"
Cohesion: 0.33
Nodes (6): with, distribution, java-version, name, path, retention-days

### Community 84 - "View"
Cohesion: 0.13
Nodes (11): Folgen, PlayerSeite, .body, Feldart, dev, eps, set, .kopf (+3 more)

### Community 85 - "Einstellungen.swift"
Cohesion: 0.17
Nodes (13): DownloadsEinstellen, .body, MitteilungenListe, .body, MitteilungenSeite, .body, Profile, .body (+5 more)

### Community 86 - "_NativeState"
Cohesion: 0.15
Nodes (13): GlassEdge, _GlassEdgeState, GlassGroup, _GlassGroupState, GlassSegments, _GlassSegmentsState, GlassSurface, _GlassSurfaceState (+5 more)

### Community 87 - "View"
Cohesion: 0.05
Nodes (39): Mini, .body, Wurzel, .body, .kopf, .text, FolgenLaden, .body (+31 more)

### Community 88 - "Ziel"
Cohesion: 0.12
Nodes (15): Ziel, anfragen, anmelden, detail, downloads, einstellungen, funktionen, konten (+7 more)

### Community 89 - "Farben"
Cohesion: 0.22
Nodes (6): EnvironmentValues, .innen, Farben, Satz, View, .body

### Community 91 - "pages/update.dart"
Cohesion: 0.08
Nodes (23): _all, build, _checking, _checkNow, _connected, createState, dispose, _error (+15 more)

### Community 92 - "Store"
Cohesion: 0.14
Nodes (9): .design, .token, .userId, .userName, .cookie, .userId, Store, .deviceId (+1 more)

### Community 93 - ".state"
Cohesion: 0.25
Nodes (5): .allKeys, .muted, .name, .on, .volume

### Community 94 - "update_test.dart"
Cohesion: 0.20
Nodes (5): call, last, main, on, _Tv

### Community 95 - "randvergleich.swift"
Cohesion: 0.25
Nodes (4): .farben, farbe(), Seite, UIKit

### Community 96 - "ChangeNotifier"
Cohesion: 0.22
Nodes (8): App, Cast, Finder, Downloads, Tv, Update, TvApps, Play

### Community 97 - "Seerr"
Cohesion: 0.18
Nodes (4): alle(), Seerr, .loggedIn, StreamService

### Community 98 - "Demo"
Cohesion: 0.20
Nodes (5): Abspielen, Demo, Seiten, Uebergang, XCTest

### Community 99 - "DetailSeite"
Cohesion: 0.07
Nodes (25): zuDownloads(), abspielen(), airplayGewaehlt(), chromecast(), .body, GeraeteListe, gleicherFernseher(), hierWeiter() (+17 more)

### Community 100 - "Data"
Cohesion: 0.16
Nodes (10): CryptoKit, derive(), hmac(), PairKey, .pub, pairKeys(), proofText(), same() (+2 more)

### Community 101 - "AppModell"
Cohesion: 0.13
Nodes (3): AppModell, Wahlen, .qualities

### Community 102 - "bool get"
Cohesion: 0.40
Nodes (3): file, isIos, _look

### Community 103 - "Klappe"
Cohesion: 0.11
Nodes (12): Ebene, EbenenSchluessel, EnvironmentValues, .listenebene, Klappe, .body, .breite, Liste (+4 more)

### Community 104 - "String"
Cohesion: 0.12
Nodes (10): frist(), leitung(), Pairing, Tv, .connected, .id, .paired, TvError (+2 more)

### Community 105 - "FunktionenSeite"
Cohesion: 0.10
Nodes (18): .willkommen, FunktionenSeite, .body, Stand, Textfeld, .body, UpdateHinweis, .body (+10 more)

### Community 107 - ".body"
Cohesion: 0.13
Nodes (14): .schritt, Mosaik, .body, Beispielbild, .body, EntdeckenSeite, Block, .bloecke (+6 more)

### Community 109 - "store.dart"
Cohesion: 0.09
Nodes (15): deviceId, init, json, _migrate, _mobile, _oldKeys, prefs, randomBytes (+7 more)

### Community 111 - "Knopf"
Cohesion: 0.06
Nodes (33): Blatt, fragBlatt(), oeffne(), sende(), zeigeBlatt(), .quick, seerrAnmelden(), SeerrPasswort (+25 more)

### Community 112 - "TvPlayer"
Cohesion: 0.11
Nodes (19): TvPlayer, .audio, .audios, .duration, .episode, .error, .itemId, .line (+11 more)

### Community 114 - "Foundation"
Cohesion: 0.14
Nodes (9): Foundation, Optional, hex(), roh(), Jellydroid, Network, Observation, Security (+1 more)

### Community 116 - "feedback.py"
Cohesion: 0.25
Nodes (11): apple(), b64(), fetch(), github(), known_ids(), main(), make_token(), print_encrypted() (+3 more)

### Community 117 - ".zeile"
Cohesion: 0.10
Nodes (14): DownloadListe, .body, Speicher, .body, .body, Bildzeile, Gesehen, .body (+6 more)

### Community 118 - "String"
Cohesion: 0.43
Nodes (3): AnmeldeForm, .body, .form

### Community 119 - "Einrichtung"
Cohesion: 0.25
Nodes (7): EinrichtenSeite, .inhalt, .uebernommen, .unten, Einrichtung, koppeln(), koppelnMit()

### Community 120 - "Notify"
Cohesion: 0.22
Nodes (3): BackgroundTasks, Notify, UserNotifications

### Community 121 - "Fenster"
Cohesion: 0.12
Nodes (11): .body, Fenster, .breite, .oben, .szene, .unten, .wurzel, View (+3 more)

### Community 124 - "Wurzelrahmen"
Cohesion: 0.17
Nodes (8): Wurzelrahmen, .childForHomeIndicatorAutoHidden, .childForStatusBarHidden, .childForStatusBarStyle, .dunkel, .preferredStatusBarStyle, .prefersHomeIndicatorAutoHidden, .prefersStatusBarHidden

### Community 125 - "TvWahl"
Cohesion: 0.17
Nodes (11): Codefeld, .body, Fund, koppelFehler(), TvWahl, .body, .liste, .meldungstext (+3 more)

### Community 126 - "Sicht"
Cohesion: 0.19
Nodes (3): Kamera, Sicht, .layerClass

### Community 127 - "testflight.yml"
Cohesion: 0.18
Nodes (10): concurrency, group, defaults, run, name, on, workflow_dispatch, permissions (+2 more)

### Community 128 - "Einrichten.swift"
Cohesion: 0.17
Nodes (5): Zeitablauf, Ecken, kontenVomFernseher(), Schritte, .body

### Community 131 - "Dicke"
Cohesion: 0.40
Nodes (5): Dicke, fett, halb, mittel, normal

### Community 132 - "iosTest"
Cohesion: 0.22
Nodes (9): name, needs, runs-on, strategy, timeout-minutes, iosTest, teil, fail-fast (+1 more)

### Community 134 - "Meldungen"
Cohesion: 0.28
Nodes (3): Meldungen, Bild, .body

### Community 136 - "Ereignis"
Cohesion: 0.18
Nodes (8): Ereignis, airplay, ausgang, bildInBild, ende, fehler, stand, zurueck

### Community 137 - "TvApp"
Cohesion: 0.39
Nodes (4): TvApp, .id, TvApps, .favs

### Community 140 - "TvLink"
Cohesion: 0.33
Nodes (6): TvLink, away, connected, none, searching, unknown

### Community 141 - "pruefen"
Cohesion: 0.40
Nodes (5): pruefen, if, name, runs-on, timeout-minutes

### Community 151 - "srt.dart"
Cohesion: 0.18
Nodes (8): at, end, parse, Srt, SubtitleLine, _tags, text, _time

### Community 154 - "Farben.swift"
Cohesion: 0.18
Nodes (8): .body, FarbenSchluessel, InnenSchluessel, Mass, Zeit, .ruhig, AufGlas, ReiterSchluessel

### Community 155 - ".at"
Cohesion: 0.39
Nodes (3): Srt, Zeitzeile, .line

### Community 157 - "Schrift"
Cohesion: 0.29
Nodes (7): Schrift, displayFett, displayHalb, displayMittel, text, textHalb, textMittel

### Community 161 - "iosPaket"
Cohesion: 0.40
Nodes (5): if, name, runs-on, timeout-minutes, iosPaket

## Knowledge Gaps
- **1377 isolated node(s):** `_ui`, `_panel`, `_stayOn`, `_dragging`, `_jumpTimer` (+1372 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1909 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **47 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `PlayerSeite` connect `View` to `Kasten`, `Ic`, `View`, `DetailSeite`?**
  _High betweenness centrality (0.198) - this node is a cross-community bridge._
- **Are the 6 inferred relationships involving `J` (e.g. with `.start()` and `.markedMissing`) actually correct?**
  _`J` has 6 INFERRED edges - model-reasoned connections that need verification._
- **What connects `_ui`, `_panel`, `_stayOn` to the rest of the system?**
  _1377 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `components.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.012903225806451613 - nodes in this community are weakly interconnected._
- **Why does `Untertitelbild` connect `View` to `View`?**
  _High betweenness centrality (0.102) - this node is a cross-community bridge._
- **Should `tv.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.02631578947368421 - nodes in this community are weakly interconnected._
- **Why does `J` connect `J` to `View`, `Downloads`, `Jellyfin`, `Kasten`, `Modelle.swift`, `Cast`, `Seerr`, `String`, `FunktionenSeite`, `TvPlayer`, `Notify`, `SceneDelegate`?**
  _High betweenness centrality (0.062) - this node is a cross-community bridge._