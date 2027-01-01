# Graph Report - jellydroid-app  (2027-01-01)

## Corpus Check
- 118 files · ~112,408 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 31 file(s) not represented in the graph (top: .xml 12, .ttf 6, (none) 4)

## Summary
- 3760 nodes · 7126 edges · 167 communities (122 shown, 45 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 764 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `255a161e`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- components.dart
- tv.dart
- play.dart
- VideoPlayer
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
- ViewModifier
- seerr.dart
- StatelessWidget
- notify.dart
- tiles.dart
- detail.dart
- discover.dart
- native.dart
- SetupFlow
- shell.dart
- _
- tv_crypto.dart
- start_playback.dart
- library.dart
- SeriesDownloadSheet
- PillButton
- SheetFrame
- bool get
- routes.dart
- discovery.dart
- cast_test.dart
- PlayerBridge
- feedback.yml
- iPhone-App zu TestFlight
- Jellyfin
- SubpageHeader
- MainActivity
- VideoView
- ImageLoader
- Play
- sign.py
- .build
- PlayerSurface
- .failureText
- analysis_options.yaml
- PillButton
- liquid.dart
- testflight.yml
- RowBox
- Downloader
- TopEdge
- Cast
- RemotePlayback
- _HitFilter
- Ic
- Media
- Finder
- with
- Downloads
- .impact
- dart:async
- _RenderHitFilter
- Seerr
- .sortControl
- .lowerPart
- icons.dart
- .pause
- List
- core/update.dart
- J
- check.yml
- PlayerPage
- DetailPage
- iphone_only
- _NativeState
- Update
- Color
- pages/update.dart
- Store
- Tv
- .rowFor
- edge_comparison.swift
- settings.dart
- ImageRow
- Demo
- Data
- AppModel
- showToast
- TvApp
- String
- TimeRow
- AtMost
- FeaturesPage
- update_test.dart
- store.dart
- Track
- Pressing
- TvPlayer
- srt.dart
- Foundation
- demo.py
- feedback.py
- SearchPage
- VideoView
- Destination
- ChangeNotifier
- .application
- SceneDelegate
- RootController
- String
- Notify
- testflight.yml
- iosTest
- CoreTests
- .application
- SetupPage.swift
- android
- Router
- ios
- AppWindow
- PlayerEvent
- .glassSurface
- showToast
- iosPackage
- State
- H
- test_films.sh script
- _HoldButton
- Pressable
- _Sheet
- _OvalTransform
- _GlassButtonBody
- _SheetRoute
- _PressGrow
- AppFont
- TvLink
- .start

## God Nodes (most connected - your core abstractions)
1. `Jellyfin` - 57 edges
2. `Play` - 55 edges
3. `VideoPlayer` - 54 edges
4. `Media` - 50 edges
5. `RemotePlayback` - 44 edges
6. `Tv` - 42 edges
7. `_` - 38 edges
8. `PillButton` - 37 edges
9. `Downloads` - 36 edges
10. `Cast` - 35 edges

## Surprising Connections (you probably didn't know these)
- `.results` --references--> `Media`  [INFERRED]
  iphone/Jellydroid/Pages/DiscoverPage.swift → iphone/Jellydroid/Core/Models.swift
- `.body` --calls--> `SamplePhoto`  [INFERRED]
  iphone/Jellydroid/Pages/SetupPage.swift → iphone/Jellydroid/Pages/DiscoverPage.swift
- `.body` --calls--> `Pressing`  [INFERRED]
  iphone/Jellydroid/UI/ScrollPage.swift → iphone/Jellydroid/UI/Glass.swift
- `.body` --calls--> `Ic`  [INFERRED]
  iphone/Jellydroid/Pages/TvPage.swift → iphone/Jellydroid/UI/Icons.swift
- `.symbol` --calls--> `Ic`  [INFERRED]
  iphone/Jellydroid/UI/Buttons.swift → iphone/Jellydroid/UI/Icons.swift

## Import Cycles
- None detected.

## Communities (167 total, 45 thin omitted)

### Community 0 - "components.dart"
Cohesion: 0.01
Nodes (122): _a, action, actions, address, align, alignLeft, arrow, back (+114 more)

### Community 1 - "tv.dart"
Cohesion: 0.03
Nodes (66): active, adopt, allKeys, at, audio, call, close, cmd (+58 more)

### Community 2 - "play.dart"
Cohesion: 0.03
Nodes (68): active, airplay, airplayName, _apply, aspect, at, audios, _castState (+60 more)

### Community 3 - "VideoPlayer"
Cohesion: 0.12
Nodes (4): VideoPlayer, .outputVolumeLevel, .screenBrightness, .window

### Community 4 - "models.dart"
Cohesion: 0.03
Nodes (55): channels, childCount, clock, codec, contains, end, episodes, external (+47 more)

### Community 5 - "setup.dart"
Cohesion: 0.03
Nodes (65): accountsFromTv, _b, _back, _below, _body, build, _busy, _c (+57 more)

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
Nodes (45): audio, blurry, build, createState, current, deviceName, dispose, _dragging (+37 more)

### Community 10 - "core/downloads.dart"
Cohesion: 0.04
Nodes (52): add, addAll, after, bitrate, _dir, done, Download, estimate (+44 more)

### Community 11 - "pages/tv.dart"
Cohesion: 0.03
Nodes (73): DetailPage, DiscoverPage, CollectionPage, NowPlayingPage, PlayerPage, ScanPage, SetupPage, SignInForm (+65 more)

### Community 12 - "player.dart"
Cohesion: 0.05
Nodes (38): _adjust, _bar, _beginAdjust, _brightness, build, _c, _close, createState (+30 more)

### Community 13 - "dependencies"
Cohesion: 0.05
Nodes (38): dependencies, background_downloader, bonsoir, cached_network_image, connectivity_plus, cupertino_ui, flutter, flutter_local_notifications (+30 more)

### Community 14 - "ViewModifier"
Cohesion: 0.25
Nodes (3): LegacySheet, .body, Metrics

### Community 15 - "seerr.dart"
Cohesion: 0.06
Nodes (30): adopt, _ago, check, _cookie, detail, _finish, _list, loggedIn (+22 more)

### Community 16 - "StatelessWidget"
Cohesion: 0.05
Nodes (41): Avatar, BarGlass, Block, CharacterKey, CheckMark, ChevronCircle, Chip, ConnectionStatus (+33 more)

### Community 18 - "notify.dart"
Cohesion: 0.10
Nodes (11): ask, backgroundMain, check, init, Notify, _p, plan, setup (+3 more)

### Community 19 - "tiles.dart"
Cohesion: 0.06
Nodes (22): available, below, build, checked, current, fallback, heightOf, HeroImage (+14 more)

### Community 20 - "detail.dart"
Cohesion: 0.06
Nodes (32): _Action, _audioIndex, build, createState, _DetailPageState, dispose, _episode, _episodes (+24 more)

### Community 21 - "discover.dart"
Cohesion: 0.06
Nodes (25): _b, build, _c, createState, dispose, _f, _Genre, _genres (+17 more)

### Community 22 - "native.dart"
Cohesion: 0.06
Nodes (28): airplay, audio, autoPip, available, brightness, build, _caps, close (+20 more)

### Community 23 - "SetupFlow"
Cohesion: 0.18
Nodes (11): Mosaic, .body, SetupFlow, SetupPage, .contentView, .footerBar, .stepSize, .takenOver (+3 more)

### Community 24 - "shell.dart"
Cohesion: 0.06
Nodes (26): BottomBar, _bottomInset, build, builder, children, controller, createState, dispose (+18 more)

### Community 25 - "_"
Cohesion: 0.05
Nodes (34): _InnerRadius, _GroupScope, _, a, avatars, build, child, colors (+26 more)

### Community 26 - "tv_crypto.dart"
Cohesion: 0.07
Nodes (23): _bytes, _curve, _d, derive, hmac, _int, join, _key (+15 more)

### Community 27 - "start_playback.dart"
Cohesion: 0.06
Nodes (27): FullScreenRoute, airplaySelected, build, chromecast, continueHere, createState, DeviceButton, _DeviceListState (+19 more)

### Community 28 - "library.dart"
Cohesion: 0.07
Nodes (23): build, _check, children, _CollectionPageState, createState, dispose, _error, _f (+15 more)

### Community 29 - "SeriesDownloadSheet"
Cohesion: 0.14
Nodes (22): openDownloads(), .actionButtons, .seasonList, DownloadSheet, nextEpisodes(), RequestSheet, .seriesItem, seasonsOf() (+14 more)

### Community 30 - "PillButton"
Cohesion: 0.10
Nodes (33): push(), selectTab(), .castRow, .body, .body, HomePage, .body, NoticeBox (+25 more)

### Community 31 - "SheetFrame"
Cohesion: 0.08
Nodes (24): MainTabs, .body, Mini, .body, .body, AccountsPage, DownloadSettings, .body (+16 more)

### Community 32 - "bool get"
Cohesion: 0.40
Nodes (3): file, isIos, _look

### Community 33 - "routes.dart"
Cohesion: 0.07
Nodes (20): SubtitleText, .body, barrierColor, currentTab, didPop, didPush, didRemove, didReplace (+12 more)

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

### Community 39 - "Jellyfin"
Cohesion: 0.10
Nodes (5): Jellyfin, .extra, .headers, .loggedIn, .u

### Community 40 - "SubpageHeader"
Cohesion: 0.08
Nodes (16): SignInPage, .body, goBack, DragScale, EnvironmentValues, .tabNumber, .body, PageBackground (+8 more)

### Community 42 - "VideoView"
Cohesion: 0.29
Nodes (5): AVFoundation, AVKit, VideoSurface, Box, MediaPlayer

### Community 43 - "ImageLoader"
Cohesion: 0.17
Nodes (5): ImageLoader, .body, RemoteImage, .body, View

### Community 44 - "Play"
Cohesion: 0.09
Nodes (7): makeProfile(), Play, .active, .far, .inOutro, .remaining, .subtitle

### Community 45 - "sign.py"
Cohesion: 0.22
Nodes (8): api(), b64(), cleanup(), make_token(), remember(), run(), sign(), sign_code()

### Community 47 - "PlayerSurface"
Cohesion: 0.17
Nodes (3): CameraPreview, PlayerSurface, .layerClass

### Community 48 - ".failureText"
Cohesion: 0.10
Nodes (20): AllApps, .body, AppRow, .body, AppTile, SourceCache, .body, TileKey (+12 more)

### Community 49 - "analysis_options.yaml"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 51 - "PillButton"
Cohesion: 0.11
Nodes (21): .body, CharacterKey, Chip, .body, Chips, .body, RoundButton, .symbol (+13 more)

### Community 52 - "liquid.dart"
Cohesion: 0.02
Nodes (78): _add, _below, build, _buttonById, _buttons, _canShow, _channel, _check (+70 more)

### Community 53 - "testflight.yml"
Cohesion: 0.13
Nodes (15): APPLE_TEAM_ID, ASC_ISSUER_ID, ASC_KEY_ID, ASC_KEY_P8, jobs, testflight, env, if (+7 more)

### Community 54 - "RowBox"
Cohesion: 0.12
Nodes (28): .body, .body, .settingsList, .body, CheckMark, .body, ChevronCircle, .body (+20 more)

### Community 56 - "TopEdge"
Cohesion: 0.17
Nodes (5): EdgeBlur, TopEdge, BlurLayer, FadeGradient, .layerClass

### Community 57 - "Cast"
Cohesion: 0.08
Nodes (8): Cast, .active, .position, CastFrame, UserError, PlayerTests, _JellydroidState, Testing

### Community 58 - "RemotePlayback"
Cohesion: 0.08
Nodes (21): RemotePlayback, .audio, .audios, .connectionLabel, .deviceName, .dur, .failureText, .image (+13 more)

### Community 60 - "Ic"
Cohesion: 0.17
Nodes (8): .hudView, .body, .body, Ic, .body, Form, .body, .body

### Community 61 - "Media"
Cohesion: 0.08
Nodes (24): clock(), gigabytes(), Media, .inLibrary, .isEpisode, .isSeerr, .isSeries, .json (+16 more)

### Community 62 - "Finder"
Cohesion: 0.16
Nodes (4): .devices, Finder, .found, Found

### Community 63 - "with"
Cohesion: 0.17
Nodes (19): steps, steps, PART, TEST, steps, steps, steps, env (+11 more)

### Community 64 - "Downloads"
Cohesion: 0.15
Nodes (5): Download, .got, .id, Downloads, .used

### Community 65 - ".impact"
Cohesion: 0.14
Nodes (5): Corners, ScanPage, .body, .body, Haptics

### Community 66 - "dart:async"
Cohesion: 0.06
Nodes (17): error, kinds, main, open, pos, server, state, waitFor (+9 more)

### Community 68 - "Seerr"
Cohesion: 0.22
Nodes (4): allOf(), Seerr, .loggedIn, StreamService

### Community 75 - ".sortControl"
Cohesion: 0.19
Nodes (8): showDetail(), captionLine(), CollectionPage, LibraryPage, .reloadKey, RequestsPage, .body, SortSheet

### Community 76 - ".lowerPart"
Cohesion: 0.21
Nodes (5): FullScreenHeader, .body, NowPlayingPage, .body, Throttle

### Community 77 - "icons.dart"
Cohesion: 0.13
Nodes (11): build, cachedPng, color, has, Ic, _images, name, _p (+3 more)

### Community 78 - ".pause"
Cohesion: 0.13
Nodes (9): DirectionPad, .body, RepeatKey, .body, SwipePad, .body, TouchGesture, WriteQueue (+1 more)

### Community 79 - "List"
Cohesion: 0.13
Nodes (12): body, cleanUrl, code, cookies, enc, _http, HttpError, json (+4 more)

### Community 80 - "core/update.dart"
Cohesion: 0.07
Nodes (25): _at, check, _checking, compare, error, featuresBetween, finished, install (+17 more)

### Community 81 - "J"
Cohesion: 0.10
Nodes (21): cleanUrl(), Deferred, .isDone, enc(), HttpError, J, .bool, .exists (+13 more)

### Community 82 - "check.yml"
Cohesion: 0.13
Nodes (14): if, name, runs-on, timeout-minutes, concurrency, cancel-in-progress, group, env (+6 more)

### Community 84 - "PlayerPage"
Cohesion: 0.11
Nodes (17): EpisodeList, PlayerPage, .body, .head, PanelKind, dev, eps, set (+9 more)

### Community 85 - "DetailPage"
Cohesion: 0.12
Nodes (8): DetailPage, CachedDetail, .fullItem, .isMissing, .isSeriesOrEpisode, .markings, .persons, .trailer

### Community 86 - "iphone_only"
Cohesion: 0.15
Nodes (13): iphone_only, test, default, description, type, on, pull_request, workflow_dispatch (+5 more)

### Community 87 - "_NativeState"
Cohesion: 0.15
Nodes (12): GlassEdge, _GlassEdgeState, _GlassGroupState, GlassSegments, _GlassSegmentsState, GlassSurface, _GlassSurfaceState, GlassSwitch (+4 more)

### Community 88 - "Update"
Cohesion: 0.12
Nodes (10): Update, .canUpdate, .failureText, .installed, .newFeatures, .openCount, .percent, .phase (+2 more)

### Community 89 - "Color"
Cohesion: 0.09
Nodes (23): .body, .body, avatarColor(), .body, ProgressLine, .body, TabKey, Color (+15 more)

### Community 91 - "pages/update.dart"
Cohesion: 0.07
Nodes (23): _all, build, _checking, _checkNow, _connected, createState, dispose, _error (+15 more)

### Community 92 - "Store"
Cohesion: 0.10
Nodes (10): .design, .token, .userId, .userName, .cookie, .userId, Store, .baseQuery (+2 more)

### Community 93 - "Tv"
Cohesion: 0.11
Nodes (10): Tv, .allKeys, .connected, .id, .muted, .name, .on, .paired (+2 more)

### Community 94 - ".rowFor"
Cohesion: 0.32
Nodes (4): DownloadList, .body, StorageBar, .body

### Community 95 - "edge_comparison.swift"
Cohesion: 0.29
Nodes (3): color(), Page, UIKit

### Community 96 - "settings.dart"
Cohesion: 0.04
Nodes (42): build, createState, didChangeAppLifecycleState, didChangeMetrics, didChangePlatformBrightness, didPushRouteInformation, initState, Jellydroid (+34 more)

### Community 97 - "ImageRow"
Cohesion: 0.14
Nodes (13): .body, HeroImage, .body, ImageRow, LightStatusBar, MediaTile, .body, RemainingTime (+5 more)

### Community 98 - "Demo"
Cohesion: 0.20
Nodes (5): Demo, PageUITests, PlaybackUITests, TransitionUITests, XCTest

### Community 100 - "Data"
Cohesion: 0.16
Nodes (10): CryptoKit, derive(), hmac(), PairKey, .pub, pairKeys(), proofText(), same() (+2 more)

### Community 101 - "AppModel"
Cohesion: 0.16
Nodes (4): AppModel, .markedMissing, Preferences, .qualities

### Community 102 - "showToast"
Cohesion: 0.25
Nodes (10): airplayPicked(), beginOn(), chromecast(), continueHere(), .body, DeviceList, isSameTv(), startPlayback() (+2 more)

### Community 103 - "TvApp"
Cohesion: 0.13
Nodes (12): DropdownLayer, OpenList, DropdownLayerModifier, DropdownList, .body, DropdownPanel, .availableWidth, .body (+4 more)

### Community 104 - "String"
Cohesion: 0.19
Nodes (6): openSocket(), Pairing, PairLink, TvError, withDeadline(), .p

### Community 105 - "TimeRow"
Cohesion: 0.39
Nodes (3): .line, Srt, TimeRow

### Community 106 - "AtMost"
Cohesion: 0.15
Nodes (3): FlowLayout, AtMost, .rowView

### Community 107 - "FeaturesPage"
Cohesion: 0.15
Nodes (11): FeaturesPage, .body, InputField, .body, TvSnapshot, J, .secretKey, .serialNumber (+3 more)

### Community 108 - "update_test.dart"
Cohesion: 0.20
Nodes (5): call, last, main, on, _Tv

### Community 109 - "store.dart"
Cohesion: 0.09
Nodes (15): deviceId, init, json, _migrate, _mobile, _oldKeys, prefs, randomBytes (+7 more)

### Community 110 - "Track"
Cohesion: 0.27
Nodes (3): .json, Track, .isImage

### Community 111 - "Pressing"
Cohesion: 0.12
Nodes (18): .body, CaptionedButton, EnvironmentValues, .onGlass, GlassButton, .body, GlassStyle, MatteSurface (+10 more)

### Community 112 - "TvPlayer"
Cohesion: 0.10
Nodes (19): TvPlayer, .audio, .audios, .duration, .episode, .error, .itemId, .line (+11 more)

### Community 113 - "srt.dart"
Cohesion: 0.18
Nodes (8): at, end, parse, Srt, SubtitleLine, _tags, text, _time

### Community 114 - "Foundation"
Cohesion: 0.26
Nodes (4): Foundation, Optional, Network, Observation

### Community 116 - "feedback.py"
Cohesion: 0.25
Nodes (11): apple(), b64(), fetch(), github(), known_ids(), main(), make_token(), print_encrypted() (+3 more)

### Community 117 - "SearchPage"
Cohesion: 0.09
Nodes (19): ActionButton, .body, .head, .text, EpisodeSkeleton, .body, DiscoverPage, Block (+11 more)

### Community 118 - "VideoView"
Cohesion: 0.25
Nodes (3): VideoView, .layerClass, .playerLayer

### Community 119 - "Destination"
Cohesion: 0.12
Nodes (15): Destination, accounts, collection, detail, downloads, features, licenses, notifications (+7 more)

### Community 121 - "ChangeNotifier"
Cohesion: 0.22
Nodes (8): App, Cast, Finder, Downloads, Tv, Update, TvApps, Play

### Community 122 - ".application"
Cohesion: 0.19
Nodes (3): AppDelegate, openNotification(), App

### Community 124 - "RootController"
Cohesion: 0.14
Nodes (10): RootController, .childForHomeIndicatorAutoHidden, .childForStatusBarHidden, .childForStatusBarStyle, .darkGlass, .preferredStatusBarStyle, .prefersHomeIndicatorAutoHidden, .prefersStatusBarHidden (+2 more)

### Community 125 - "String"
Cohesion: 0.13
Nodes (15): AboutPage, .body, CodeField, .body, Discovery, .body, SignInForm, .body (+7 more)

### Community 126 - "Notify"
Cohesion: 0.22
Nodes (3): BackgroundTasks, Notify, UserNotifications

### Community 127 - "testflight.yml"
Cohesion: 0.18
Nodes (10): concurrency, group, defaults, run, name, on, workflow_dispatch, permissions (+2 more)

### Community 128 - "iosTest"
Cohesion: 0.22
Nodes (9): name, needs, runs-on, strategy, timeout-minutes, iosTest, part, fail-fast (+1 more)

### Community 129 - "CoreTests"
Cohesion: 0.22
Nodes (4): .l, CoreTests, hex(), rawData()

### Community 131 - "SetupPage.swift"
Cohesion: 0.50
Nodes (4): accountsFromTv(), pairingError(), pairTv(), pairUsing()

### Community 134 - "android"
Cohesion: 0.29
Nodes (7): env, if, name, runs-on, timeout-minutes, ANDROID_AVD_HOME, android

### Community 135 - "Router"
Cohesion: 0.13
Nodes (14): BottomSheet, FullScreen, nowPlaying, pairing, player, openLink(), Router, .lightStatusBar (+6 more)

### Community 136 - "ios"
Cohesion: 0.29
Nodes (7): if, name, outputs, runs-on, timeout-minutes, ios, parts

### Community 137 - "AppWindow"
Cohesion: 0.17
Nodes (7): AppWindow, .activeScene, .availableWidth, .bottomInset, .rootController, .topInset, View

### Community 138 - "PlayerEvent"
Cohesion: 0.14
Nodes (8): .done, PlayerEvent, airplay, audioOutput, failureText, pictureInPicture, playbackEnded, progressUpdate

### Community 139 - ".glassSurface"
Cohesion: 0.33
Nodes (4): GlassKind, bottomBar, button, picture

### Community 140 - "showToast"
Cohesion: 0.13
Nodes (7): SeerrPassword, .body, signInToSeerr(), showToast(), ToastCenter, ToastView, .body

### Community 141 - "iosPackage"
Cohesion: 0.40
Nodes (5): if, name, runs-on, timeout-minutes, iosPackage

### Community 142 - "State"
Cohesion: 0.05
Nodes (19): _DiscoverPageState, _SearchPageState, _NowPlayingPageState, _PlayerPageState, _AccountsPageState, _LicensesPageState, _ScanPageState, _SetupPageState (+11 more)

### Community 155 - "AppFont"
Cohesion: 0.29
Nodes (7): AppFont, displayBold, displayMedium, displaySemibold, text, textMedium, textSemibold

### Community 156 - "TvLink"
Cohesion: 0.33
Nodes (6): TvLink, away, connected, none, searching, unknown

## Knowledge Gaps
- **1382 isolated node(s):** `server`, `state`, `kinds`, `error`, `pos` (+1377 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1945 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **45 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `PlayerPage` connect `PlayerPage` to `routes.dart`, `RowBox`, `Ic`?**
  _High betweenness centrality (0.182) - this node is a cross-community bridge._
- **What connects `server`, `state`, `kinds` to the rest of the system?**
  _1382 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `components.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.01282051282051282 - nodes in this community are weakly interconnected._
- **Why does `SubtitleText` connect `routes.dart` to `PlayerPage`?**
  _High betweenness centrality (0.111) - this node is a cross-community bridge._
- **Should `tv.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.02631578947368421 - nodes in this community are weakly interconnected._
- **Why does `_JellydroidState` connect `Cast` to `settings.dart`, `State`?**
  _High betweenness centrality (0.054) - this node is a cross-community bridge._
- **Should `play.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.0273972602739726 - nodes in this community are weakly interconnected._