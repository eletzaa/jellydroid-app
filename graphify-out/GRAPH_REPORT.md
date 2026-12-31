# Graph Report - jellydroid-app  (2026-12-31)

## Corpus Check
- 117 files · ~111,688 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 31 file(s) not represented in the graph (top: .xml 12, .ttf 6, (none) 4)

## Summary
- 3720 nodes · 7146 edges · 155 communities (116 shown, 39 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 792 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `6ea95676`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- bausteine.dart
- tv.dart
- play.dart
- VideoPlayer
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
- ViewModifier
- seerr.dart
- SheetFrame
- notify.dart
- kacheln.dart
- detail.dart
- start.dart
- native.dart
- SetupFlow
- shell.dart
- _
- tv_crypto.dart
- abspielen.dart
- mediathek.dart
- SeriesDownloadSheet
- View
- .lowerPart
- integration_test/player_test.dart
- wege.dart
- discovery.dart
- cast_test.dart
- PlayerBridge
- feedback.yml
- iPhone-App zu TestFlight
- Jellyfin
- .build
- MainActivity
- VideoView
- ImageLoader
- Play
- signieren.py
- .build
- PlayerSurface
- .failureText
- analysis_options.yaml
- PillButton
- liquid.dart
- testflight.yml
- RowBox
- pruefen.yml
- nur_iphone
- Cast
- RemotePlayback
- _Melder
- Ic
- Media
- Finder
- steps
- Downloads
- .impact
- dart:async
- _RenderMelder
- Seerr
- android
- ios
- icons.dart
- .pause
- List
- core/update.dart
- J
- with
- PlayerPage
- DetailPage
- _Taste
- TvPage.swift
- Update
- Palette
- pages/update.dart
- Store
- Tv
- _NativState
- randvergleich.swift
- main.dart
- .rowFor
- Demo
- einstellungen.dart
- Data
- AppModel
- showToast
- TvApp
- String
- TimeRow
- .placements
- FeaturesPage
- ChangeNotifier
- store.dart
- _Wuchs
- Glass.swift
- TvPlayer
- srt.dart
- Foundation
- demo.py
- feedback.py
- SearchPage
- SetupPage.swift
- Destination
- OptionStrip
- AppWindow
- .application
- SceneDelegate
- RootController
- String
- AtMost
- testflight.yml
- CastFrame
- CoreTests.swift
- .application
- CoreTests
- iosTest
- .init
- Router
- PlayerTests
- AnmeldeForm
- PlayerEvent
- EinrichtenSeite
- ScanSeite
- pruefen
- _SeerrPasswort
- H
- InheritedWidget
- .notifyListener
- Pressing
- _TvWahl
- .smooth
- AppFont
- TvLink
- bool get
- .start
- iosPaket

## God Nodes (most connected - your core abstractions)
1. `Jellyfin` - 57 edges
2. `Play` - 55 edges
3. `VideoPlayer` - 54 edges
4. `Media` - 51 edges
5. `RemotePlayback` - 44 edges
6. `Tv` - 42 edges
7. `EdgeInsets` - 39 edges
8. `PillButton` - 37 edges
9. `_` - 37 edges
10. `Downloads` - 36 edges

## Surprising Connections (you probably didn't know these)
- `.volume` --references--> `Tv`  [INFERRED]
  iphone/Jellydroid/Pages/NowPlayingPage.swift → iphone/Jellydroid/Core/Tv.swift
- `.body` --calls--> `RoundButton`  [INFERRED]
  iphone/Jellydroid/Pages/DetailPage.swift → iphone/Jellydroid/UI/Buttons.swift
- `.results` --references--> `Media`  [INFERRED]
  iphone/Jellydroid/Pages/DiscoverPage.swift → iphone/Jellydroid/Core/Models.swift
- `.body` --calls--> `SamplePhoto`  [INFERRED]
  iphone/Jellydroid/Pages/SetupPage.swift → iphone/Jellydroid/Pages/DiscoverPage.swift
- `.body` --calls--> `Ic`  [INFERRED]
  iphone/Jellydroid/Pages/TvPage.swift → iphone/Jellydroid/UI/Icons.swift

## Import Cycles
- None detected.

## Communities (155 total, 39 thin omitted)

### Community 0 - "bausteine.dart"
Cohesion: 0.01
Nodes (164): _a, abstand, action, actions, adresse, align, _an, Aufklapp (+156 more)

### Community 1 - "tv.dart"
Cohesion: 0.03
Nodes (65): active, adopt, allKeys, at, audio, call, close, cmd (+57 more)

### Community 2 - "play.dart"
Cohesion: 0.03
Nodes (68): active, airplay, airplayName, _apply, aspect, at, audios, _castState (+60 more)

### Community 3 - "VideoPlayer"
Cohesion: 0.07
Nodes (4): VideoPlayer, .outputVolumeLevel, .screenBrightness, .window

### Community 4 - "models.dart"
Cohesion: 0.03
Nodes (53): channels, childCount, clock, codec, contains, end, episodes, external (+45 more)

### Community 5 - "einrichten.dart"
Cohesion: 0.03
Nodes (59): Pairing, AnmeldenSeite, _art, _b, benutzer, _bisVerbunden, build, _busy (+51 more)

### Community 6 - "app.dart"
Cohesion: 0.04
Nodes (46): _b, bitraten, changed, design, discover, _due, fehler, finish (+38 more)

### Community 7 - "jellyfin.dart"
Cohesion: 0.04
Nodes (53): appVersion, auth, boxItems, byGenre, continueWatching, _device, episodes, _fields (+45 more)

### Community 8 - "cast.dart"
Cohesion: 0.04
Nodes (45): active, _again, _app, _ask, _at, _buf, CastFrame, _clear (+37 more)

### Community 9 - "laeuft.dart"
Cohesion: 0.04
Nodes (47): art, audio, blurry, build, createState, dispose, dur, Fensterkopf (+39 more)

### Community 10 - "core/downloads.dart"
Cohesion: 0.04
Nodes (51): add, addAll, after, _anmelden, bitrate, _dir, done, Download (+43 more)

### Community 11 - "fernseher.dart"
Cohesion: 0.03
Nodes (79): _Ecken, a, _alleApps, _an, AppKachel, AppReihe, banner, build (+71 more)

### Community 12 - "player.dart"
Cohesion: 0.05
Nodes (40): _bau, _bleibt, build, _c, createState, dispose, _einstellungen, _feld (+32 more)

### Community 13 - "dependencies"
Cohesion: 0.05
Nodes (38): dependencies, background_downloader, bonsoir, cached_network_image, connectivity_plus, cupertino_ui, flutter, flutter_local_notifications (+30 more)

### Community 15 - "seerr.dart"
Cohesion: 0.06
Nodes (30): adopt, _ago, check, _cookie, detail, _finish, _list, loggedIn (+22 more)

### Community 16 - "SheetFrame"
Cohesion: 0.09
Nodes (24): MainTabs, .body, AccountsPage, .body, DownloadSettings, .body, LicensesPage, NotificationSettings (+16 more)

### Community 18 - "notify.dart"
Cohesion: 0.10
Nodes (11): ask, _aufgabe, check, _da, hintergrund, init, Notify, _p (+3 more)

### Community 19 - "kacheln.dart"
Cohesion: 0.06
Nodes (22): auf, Bildzeile, build, da, ersatz, Gesehen, hoehe, jetzt (+14 more)

### Community 20 - "detail.dart"
Cohesion: 0.06
Nodes (34): Source, build, createState, _da, _datei, _dateiinfo, DetailSeite, _DetailSeiteState (+26 more)

### Community 21 - "start.dart"
Cohesion: 0.04
Nodes (39): AnfragenSeite, build, _st, _stufe, build, DownloadListe, loeschen, nurFertige (+31 more)

### Community 22 - "native.dart"
Cohesion: 0.06
Nodes (28): airplay, audio, autoPip, brightness, build, _caps, close, da (+20 more)

### Community 23 - "SetupFlow"
Cohesion: 0.18
Nodes (11): Mosaic, .body, SetupFlow, SetupPage, .contentView, .footerBar, .stepSize, .takenOver (+3 more)

### Community 24 - "shell.dart"
Cohesion: 0.06
Nodes (29): _bau, build, builder, children, controller, createState, dispose, hoehe (+21 more)

### Community 25 - "_"
Cohesion: 0.06
Nodes (31): _, a, avatare, bildglas, build, child, dark, disp (+23 more)

### Community 26 - "tv_crypto.dart"
Cohesion: 0.07
Nodes (23): _bytes, _curve, _d, derive, hmac, _int, join, _key (+15 more)

### Community 27 - "abspielen.dart"
Cohesion: 0.06
Nodes (27): abspielen, airplayGewaehlt, anfrageBlatt, build, chromecast, createState, diesesGeraet, _ersetze (+19 more)

### Community 28 - "mediathek.dart"
Cohesion: 0.07
Nodes (25): Media, _anzahl, build, children, createState, dispose, _f, _fehler (+17 more)

### Community 29 - "SeriesDownloadSheet"
Cohesion: 0.15
Nodes (19): DownloadSheet, nextEpisodes(), RequestSheet, .seriesItem, seasonsOf(), seasonTitle(), SeriesDownloadSheet, .body (+11 more)

### Community 30 - "View"
Cohesion: 0.06
Nodes (43): showDetail(), .body, HomePage, .body, NoticeBox, ProfileButton, captionLine(), CollectionPage (+35 more)

### Community 31 - ".lowerPart"
Cohesion: 0.09
Nodes (17): RootView, .body, Mini, .body, clock(), FullScreenHeader, .body, NowPlayingPage (+9 more)

### Community 32 - "integration_test/player_test.dart"
Cohesion: 0.12
Nodes (9): arten, fehler, main, oeffne, pos, server, stand, warte (+1 more)

### Community 33 - "wege.dart"
Cohesion: 0.07
Nodes (20): SubtitleText, .body, ausrichten, aussen, barrierColor, didPop, didPush, didRemove (+12 more)

### Community 34 - "discovery.dart"
Cohesion: 0.12
Nodes (11): _all, attrs, _d, Found, host, port, restart, start (+3 more)

### Community 35 - "cast_test.dart"
Cohesion: 0.08
Nodes (16): _antwort, Empfaenger, gestartet, letzte, log, main, medien, s (+8 more)

### Community 37 - "feedback.yml"
Cohesion: 0.06
Nodes (31): name, runs-on, steps, timeout-minutes, concurrency, group, ASC_ISSUER_ID, ASC_KEY_ID (+23 more)

### Community 38 - "iPhone-App zu TestFlight"
Cohesion: 0.08
Nodes (23): Abspielen auf, Bauen, Download, Downloads, Fernbedienung, Funktionen, Inhalt, Jellydroid für iPhone und Android (+15 more)

### Community 39 - "Jellyfin"
Cohesion: 0.10
Nodes (5): Jellyfin, .extra, .headers, .loggedIn, .u

### Community 42 - "VideoView"
Cohesion: 0.14
Nodes (8): AVFoundation, AVKit, VideoSurface, Box, VideoView, .layerClass, .playerLayer, MediaPlayer

### Community 44 - "Play"
Cohesion: 0.10
Nodes (6): makeProfile(), Play, .active, .far, .inOutro, .remaining

### Community 45 - "signieren.py"
Cohesion: 0.20
Nodes (8): api(), aufraeumen(), b64(), lauf(), marke(), merke(), signieren(), zeichne()

### Community 47 - "PlayerSurface"
Cohesion: 0.17
Nodes (3): CameraPreview, PlayerSurface, .layerClass

### Community 48 - ".failureText"
Cohesion: 0.10
Nodes (17): BottomSheet, openDownloads(), openLink(), selectTab(), showConfirmSheet(), showSheet(), transmit(), .emptyView (+9 more)

### Community 49 - "analysis_options.yaml"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 51 - "PillButton"
Cohesion: 0.22
Nodes (10): CharacterKey, Chip, .body, Chips, .body, PillButton, RoundButton, SearchFieldButton (+2 more)

### Community 52 - "liquid.dart"
Cohesion: 0.02
Nodes (79): _ansicht, art, _bilder, build, child, _codec, createRenderObject, createState (+71 more)

### Community 53 - "testflight.yml"
Cohesion: 0.13
Nodes (15): APPLE_TEAM_ID, ASC_ISSUER_ID, ASC_KEY_ID, ASC_KEY_P8, jobs, testflight, env, if (+7 more)

### Community 54 - "RowBox"
Cohesion: 0.11
Nodes (31): .body, .body, .body, .settingsList, .body, .body, .body, .body (+23 more)

### Community 55 - "pruefen.yml"
Cohesion: 0.17
Nodes (11): concurrency, cancel-in-progress, group, env, FLUTTER, jobs, name, permissions (+3 more)

### Community 56 - "nur_iphone"
Cohesion: 0.15
Nodes (13): nur_iphone, test, default, description, type, on, pull_request, workflow_dispatch (+5 more)

### Community 57 - "Cast"
Cohesion: 0.17
Nodes (4): Cast, .active, .position, UserError

### Community 58 - "RemotePlayback"
Cohesion: 0.08
Nodes (22): RemotePlayback, .audio, .audios, .connectionLabel, .deviceName, .dur, .failureText, .image (+14 more)

### Community 60 - "Ic"
Cohesion: 0.09
Nodes (21): .seasonList, .body, .body, .hudView, .symbol, GlassGroup, .body, Ic (+13 more)

### Community 61 - "Media"
Cohesion: 0.08
Nodes (23): gigabytes(), Media, .inLibrary, .isEpisode, .isSeerr, .isSeries, .json, .kind (+15 more)

### Community 62 - "Finder"
Cohesion: 0.14
Nodes (4): .devices, Finder, .found, Found

### Community 63 - "steps"
Cohesion: 0.27
Nodes (13): steps, TEIL, TEST, steps, steps, steps, steps, env (+5 more)

### Community 64 - "Downloads"
Cohesion: 0.06
Nodes (12): BackgroundTasks, Download, .got, .id, .json, Downloader, Downloads, .used (+4 more)

### Community 65 - ".impact"
Cohesion: 0.13
Nodes (8): Corners, ScanPage, .body, .body, PageBackground, .body, .body, Haptics

### Community 66 - "dart:async"
Cohesion: 0.08
Nodes (11): main, main, huelle, main, folge, main, an, call (+3 more)

### Community 68 - "Seerr"
Cohesion: 0.21
Nodes (4): allOf(), Seerr, .loggedIn, StreamService

### Community 75 - "android"
Cohesion: 0.29
Nodes (7): env, if, name, runs-on, timeout-minutes, ANDROID_AVD_HOME, android

### Community 76 - "ios"
Cohesion: 0.29
Nodes (7): if, name, outputs, runs-on, timeout-minutes, ios, teile

### Community 77 - "icons.dart"
Cohesion: 0.12
Nodes (11): _bilder, build, color, fertig, has, Ic, name, _p (+3 more)

### Community 78 - ".pause"
Cohesion: 0.16
Nodes (11): DirectionPad, .body, RepeatKey, .body, SwipePad, .body, TouchGesture, WriteQueue (+3 more)

### Community 79 - "List"
Cohesion: 0.12
Nodes (12): body, cleanUrl, code, cookies, enc, _http, HttpError, json (+4 more)

### Community 80 - "core/update.dart"
Cohesion: 0.07
Nodes (25): ab, _at, fehler, fertig, _gestartet, hoechste, kann, _latest (+17 more)

### Community 81 - "J"
Cohesion: 0.09
Nodes (21): .markedMissing, cleanUrl(), Deferred, .isDone, enc(), HttpError, J, .bool (+13 more)

### Community 82 - "with"
Cohesion: 0.33
Nodes (6): with, distribution, java-version, name, path, retention-days

### Community 84 - "PlayerPage"
Cohesion: 0.14
Nodes (10): EpisodeList, PlayerPage, .body, .head, PanelKind, dev, eps, set (+2 more)

### Community 85 - "DetailPage"
Cohesion: 0.09
Nodes (17): ActionButton, .body, DetailPage, .actionButtons, .body, CachedDetail, .fullItem, .isMissing (+9 more)

### Community 87 - "TvPage.swift"
Cohesion: 0.24
Nodes (9): AllApps, .body, AppRow, .body, AppTile, TvApp, .id, TvApps (+1 more)

### Community 88 - "Update"
Cohesion: 0.13
Nodes (10): Update, .canUpdate, .failureText, .installed, .newFeatures, .openCount, .percent, .phase (+2 more)

### Community 89 - "Palette"
Cohesion: 0.11
Nodes (16): OnGlassKey, .body, TabKey, EnvironmentValues, .innerRadius, .palette, FontWeight, boldWeight (+8 more)

### Community 91 - "pages/update.dart"
Cohesion: 0.08
Nodes (23): _alle, _anmelden, build, createState, _da, dispose, _fehler, _feld (+15 more)

### Community 92 - "Store"
Cohesion: 0.14
Nodes (9): .design, .token, .userId, .userName, .cookie, .userId, Store, .baseQuery (+1 more)

### Community 93 - "Tv"
Cohesion: 0.13
Nodes (9): Tv, .allKeys, .connected, .id, .muted, .name, .on, .paired (+1 more)

### Community 94 - "_NativState"
Cohesion: 0.15
Nodes (12): Glasbild, _GlasbildState, GlasGruppe, _GlasGruppeState, _GlasrandState, GlasSchalter, _GlasSchalterState, GlasTabs (+4 more)

### Community 95 - "randvergleich.swift"
Cohesion: 0.29
Nodes (3): farbe(), Seite, UIKit

### Community 96 - "main.dart"
Cohesion: 0.07
Nodes (16): build, createState, didChangeAppLifecycleState, didChangeMetrics, didChangePlatformBrightness, didPushRouteInformation, initState, Jellydroid (+8 more)

### Community 97 - ".rowFor"
Cohesion: 0.32
Nodes (4): DownloadList, .body, StorageBar, .body

### Community 98 - "Demo"
Cohesion: 0.20
Nodes (5): Demo, PageUITests, PlaybackUITests, TransitionUITests, XCTest

### Community 99 - "einstellungen.dart"
Cohesion: 0.09
Nodes (19): alle, build, createState, DownloadsEinstellen, EinstellungenSeite, initState, _jf, KontenSeite (+11 more)

### Community 100 - "Data"
Cohesion: 0.16
Nodes (10): CryptoKit, derive(), hmac(), PairKey, .pub, pairKeys(), proofText(), same() (+2 more)

### Community 101 - "AppModel"
Cohesion: 0.13
Nodes (3): AppModel, Preferences, .qualities

### Community 102 - "showToast"
Cohesion: 0.13
Nodes (14): airplayPicked(), beginOn(), chromecast(), continueHere(), .body, DeviceList, isSameTv(), startPlayback() (+6 more)

### Community 103 - "TvApp"
Cohesion: 0.13
Nodes (12): DropdownLayer, OpenList, DropdownLayerModifier, DropdownList, .body, DropdownPanel, .availableWidth, .body (+4 more)

### Community 104 - "String"
Cohesion: 0.22
Nodes (6): jsonText(), openSocket(), Pairing, TvError, withDeadline(), .p

### Community 105 - "TimeRow"
Cohesion: 0.39
Nodes (3): .line, Srt, TimeRow

### Community 107 - "FeaturesPage"
Cohesion: 0.14
Nodes (11): FeaturesPage, .body, InputField, .body, TvSnapshot, J, .secretKey, .serialNumber (+3 more)

### Community 108 - "ChangeNotifier"
Cohesion: 0.22
Nodes (8): App, Cast, Finder, Downloads, Tv, Update, TvApps, Play

### Community 109 - "store.dart"
Cohesion: 0.10
Nodes (13): deviceId, init, json, _mobile, prefs, randomBytes, randomId, _rnd (+5 more)

### Community 111 - "Glass.swift"
Cohesion: 0.07
Nodes (21): CaptionedButton, EdgeBlur, TopEdge, FadeGradient, .layerClass, StepperButton, EnvironmentValues, .onGlass (+13 more)

### Community 112 - "TvPlayer"
Cohesion: 0.10
Nodes (19): TvPlayer, .audio, .audios, .duration, .episode, .error, .itemId, .line (+11 more)

### Community 113 - "srt.dart"
Cohesion: 0.18
Nodes (8): at, end, parse, Srt, _tags, text, _time, Zeitzeile

### Community 114 - "Foundation"
Cohesion: 0.22
Nodes (5): Foundation, Optional, Network, Observation, Security

### Community 116 - "feedback.py"
Cohesion: 0.25
Nodes (11): apple(), b64(), bekannte(), geheim(), github(), hole(), kurz(), main() (+3 more)

### Community 117 - "SearchPage"
Cohesion: 0.14
Nodes (14): .head, DiscoverPage, Block, .blocks, SamplePhoto, .body, SearchPage, .body (+6 more)

### Community 118 - "SetupPage.swift"
Cohesion: 0.42
Nodes (4): accountsFromTv(), pairingError(), pairTv(), pairUsing()

### Community 119 - "Destination"
Cohesion: 0.12
Nodes (15): Destination, accounts, collection, detail, downloads, features, licenses, notifications (+7 more)

### Community 120 - "OptionStrip"
Cohesion: 0.27
Nodes (3): .body, OptionStrip, PressTracker

### Community 121 - "AppWindow"
Cohesion: 0.13
Nodes (8): AppWindow, .activeScene, .availableWidth, .bottomInset, .rootController, .topInset, LegacySheet, View

### Community 122 - ".application"
Cohesion: 0.19
Nodes (3): AppDelegate, openNotification(), App

### Community 124 - "RootController"
Cohesion: 0.17
Nodes (8): RootController, .childForHomeIndicatorAutoHidden, .childForStatusBarHidden, .childForStatusBarStyle, .darkGlass, .preferredStatusBarStyle, .prefersHomeIndicatorAutoHidden, .prefersStatusBarHidden

### Community 125 - "String"
Cohesion: 0.13
Nodes (15): AboutPage, .body, CodeField, .body, Discovery, .body, SignInForm, .body (+7 more)

### Community 127 - "testflight.yml"
Cohesion: 0.18
Nodes (10): concurrency, group, defaults, run, name, on, workflow_dispatch, permissions (+2 more)

### Community 129 - "CoreTests.swift"
Cohesion: 0.36
Nodes (4): hex(), rawData(), Jellydroid, Testing

### Community 132 - "iosTest"
Cohesion: 0.22
Nodes (9): name, needs, runs-on, strategy, timeout-minutes, iosTest, teil, fail-fast (+1 more)

### Community 135 - "Router"
Cohesion: 0.18
Nodes (9): FullScreen, nowPlaying, pairing, player, Router, .lightStatusBar, ScrollRequest, .sheetItem (+1 more)

### Community 138 - "PlayerEvent"
Cohesion: 0.25
Nodes (8): PlayerEvent, airplay, audioOutput, failureText, goBack, pictureInPicture, playbackEnded, progressUpdate

### Community 141 - "pruefen"
Cohesion: 0.40
Nodes (5): pruefen, if, name, runs-on, timeout-minutes

### Community 144 - "InheritedWidget"
Cohesion: 0.50
Nodes (3): _Innen, _InGruppe, Design

### Community 146 - "Pressing"
Cohesion: 0.08
Nodes (26): push(), .castRow, .body, .body, .body, .body, .body, .body (+18 more)

### Community 154 - ".smooth"
Cohesion: 0.40
Nodes (3): .body, Motion, .reducedMotion

### Community 155 - "AppFont"
Cohesion: 0.29
Nodes (7): AppFont, displayBold, displayMedium, displaySemibold, text, textMedium, textSemibold

### Community 156 - "TvLink"
Cohesion: 0.33
Nodes (6): TvLink, away, connected, none, searching, unknown

### Community 157 - "bool get"
Cohesion: 0.40
Nodes (3): datei, istIos, _wie

### Community 161 - "iosPaket"
Cohesion: 0.40
Nodes (5): if, name, runs-on, timeout-minutes, iosPaket

## Knowledge Gaps
- **1372 isolated node(s):** `.darkGlass`, `.preferredStatusBarStyle`, `.childForStatusBarStyle`, `.childForStatusBarHidden`, `.childForHomeIndicatorAutoHidden` (+1367 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1903 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **39 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `PlayerPage` connect `PlayerPage` to `View`, `.lowerPart`, `wege.dart`, `RowBox`, `Ic`?**
  _High betweenness centrality (0.211) - this node is a cross-community bridge._
- **What connects `.darkGlass`, `.preferredStatusBarStyle`, `.childForStatusBarStyle` to the rest of the system?**
  _1372 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `bausteine.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.011772819072952072 - nodes in this community are weakly interconnected._
- **Why does `SubtitleText` connect `wege.dart` to `View`, `PlayerPage`?**
  _High betweenness centrality (0.109) - this node is a cross-community bridge._
- **Should `tv.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.0273972602739726 - nodes in this community are weakly interconnected._
- **Why does `Media` connect `Media` to `SeriesDownloadSheet`, `View`, `Play`, `RowBox`, `Ic`, `PlayerPage`, `DetailPage`, `AppModel`, `TvApp`, `SearchPage`, `PlayerTests`?**
  _High betweenness centrality (0.067) - this node is a cross-community bridge._
- **Should `play.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.0273972602739726 - nodes in this community are weakly interconnected._