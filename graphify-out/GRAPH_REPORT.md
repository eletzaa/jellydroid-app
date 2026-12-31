# Graph Report - jellydroid-app  (2026-12-31)

## Corpus Check
- 117 files · ~111,309 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 31 file(s) not represented in the graph (top: .xml 12, .ttf 6, (none) 4)

## Summary
- 3716 nodes · 7138 edges · 160 communities (119 shown, 41 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 787 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `94917c87`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- bausteine.dart
- tv.dart
- play.dart
- Spieler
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
- EdgeInsets
- seerr.dart
- View
- notify.dart
- kacheln.dart
- detail.dart
- einstellungen.dart
- native.dart
- entdecken.dart
- shell.dart
- _
- tv_crypto.dart
- abspielen.dart
- mediathek.dart
- Media
- Knopf
- Glas.swift
- Lader
- wege.dart
- discovery.dart
- cast_test.dart
- PlayerBridge
- feedback.yml
- iPhone-App zu TestFlight
- Downloads
- .build
- MainActivity
- VideoView
- Bilder
- Play
- signieren.py
- .build
- Jellyfin
- meldung
- analysis_options.yaml
- Seite
- liquid.dart
- testflight.yml
- Kasten
- pruefen.yml
- nur_iphone
- Update
- Fern
- _Melder
- Ic
- integration_test/player_test.dart
- Cast
- steps
- .sortierung
- Spieler.swift
- package:cupertino_ui/cupertino_ui.dart
- _RenderMelder
- android
- ios
- icons.dart
- .taste
- List
- core/update.dart
- J
- with
- View
- seite
- _Taste
- SwiftUI
- Ziel
- Farben
- pages/update.dart
- Store
- Tv
- _NativState
- randvergleich.swift
- Fehler
- Seerr
- Demo
- DetailSeite
- Data
- AppModell
- Track
- Klappe
- String
- FunktionenSeite
- Hoechstens
- .body
- SpielerTests
- store.dart
- _Wuchs
- Blattrahmen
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
- .stoss
- iosTest
- .init
- Meldungen
- Ereignis
- TvApp
- .pictureInPictureController
- KernTests
- TvLink
- pruefen
- H
- InheritedWidget
- AnmeldeForm
- EinrichtenSeite
- ScanSeite
- srt.dart
- .weich
- _SeerrPasswort
- Farben.swift
- .at
- .json
- Schrift
- _TvWahl
- iosPaket

## God Nodes (most connected - your core abstractions)
1. `J` - 59 edges
2. `Jellyfin` - 57 edges
3. `Play` - 55 edges
4. `Spieler` - 54 edges
5. `Media` - 50 edges
6. `Fern` - 43 edges
7. `Tv` - 42 edges
8. `EdgeInsets` - 39 edges
9. `Knopf` - 37 edges
10. `_` - 37 edges

## Surprising Connections (you probably didn't know these)
- `.volume` --references--> `Tv`  [INFERRED]
  iphone/Jellydroid/Seiten/Laeuft.swift → iphone/Jellydroid/Kern/Fernseher.swift
- `.markedMissing` --calls--> `J`  [INFERRED]
  iphone/Jellydroid/Kern/AppModell.swift → iphone/Jellydroid/Kern/Netz.swift
- `.body` --calls--> `Rund`  [INFERRED]
  iphone/Jellydroid/Seiten/Detail.swift → iphone/Jellydroid/UI/Knoepfe.swift
- `.body` --calls--> `Rund`  [INFERRED]
  iphone/Jellydroid/Seiten/Laeuft.swift → iphone/Jellydroid/UI/Knoepfe.swift
- `.body` --calls--> `Beispielbild`  [INFERRED]
  iphone/Jellydroid/Seiten/Einrichten.swift → iphone/Jellydroid/Seiten/Entdecken.swift

## Import Cycles
- None detected.

## Communities (160 total, 41 thin omitted)

### Community 0 - "bausteine.dart"
Cohesion: 0.01
Nodes (164): _a, abstand, action, actions, adresse, align, _an, Aufklapp (+156 more)

### Community 1 - "tv.dart"
Cohesion: 0.03
Nodes (65): active, adopt, allKeys, at, audio, call, close, cmd (+57 more)

### Community 2 - "play.dart"
Cohesion: 0.03
Nodes (68): active, airplay, airplayName, _apply, aspect, at, audios, _castState (+60 more)

### Community 3 - "Spieler"
Cohesion: 0.11
Nodes (4): Spieler, .helligkeit, .lautstaerke, .window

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

### Community 14 - "EdgeInsets"
Cohesion: 0.08
Nodes (27): .body, .staffeln, .schritt, .willkommen, Mosaik, .body, .body, GlasGruppe (+19 more)

### Community 15 - "seerr.dart"
Cohesion: 0.06
Nodes (31): Media, adopt, _ago, check, _cookie, detail, _finish, _list (+23 more)

### Community 16 - "View"
Cohesion: 0.12
Nodes (19): AlleApps, .body, AppKachel, AppReihe, .body, FernseherSeite, .body, .kopf (+11 more)

### Community 18 - "notify.dart"
Cohesion: 0.09
Nodes (11): ask, _aufgabe, check, _da, hintergrund, init, Notify, _p (+3 more)

### Community 19 - "kacheln.dart"
Cohesion: 0.06
Nodes (22): auf, Bildzeile, build, da, ersatz, Gesehen, hoehe, jetzt (+14 more)

### Community 20 - "detail.dart"
Cohesion: 0.06
Nodes (34): Source, build, createState, _da, _datei, _dateiinfo, DetailSeite, _DetailSeiteState (+26 more)

### Community 21 - "einstellungen.dart"
Cohesion: 0.03
Nodes (48): build, createState, didChangeAppLifecycleState, didChangeMetrics, didChangePlatformBrightness, didPushRouteInformation, initState, Jellydroid (+40 more)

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
Nodes (31): _, a, avatare, bildglas, build, child, dark, disp (+23 more)

### Community 26 - "tv_crypto.dart"
Cohesion: 0.07
Nodes (23): _bytes, _curve, _d, derive, hmac, _int, join, _key (+15 more)

### Community 27 - "abspielen.dart"
Cohesion: 0.06
Nodes (27): abspielen, airplayGewaehlt, anfrageBlatt, build, chromecast, createState, diesesGeraet, _ersetze (+19 more)

### Community 28 - "mediathek.dart"
Cohesion: 0.07
Nodes (24): _anzahl, build, children, createState, dispose, _f, _fehler, initState (+16 more)

### Community 29 - "Media"
Cohesion: 0.06
Nodes (43): clock(), gigabytes(), Media, .inLibrary, .isEpisode, .isSeerr, .isSeries, .json (+35 more)

### Community 30 - "Knopf"
Cohesion: 0.12
Nodes (24): GeraeteKnopf, .body, .quick, .body, .body, Hinweis, .body, ProfilKnopf (+16 more)

### Community 31 - "Glas.swift"
Cohesion: 0.05
Nodes (27): .body, Beschriftet, .body, Druckstil, EnvironmentValues, .aufGlas, Glasart, bild (+19 more)

### Community 33 - "wege.dart"
Cohesion: 0.08
Nodes (18): ausrichten, aussen, barrierColor, didPop, didPush, didRemove, didReplace, innen (+10 more)

### Community 34 - "discovery.dart"
Cohesion: 0.08
Nodes (19): App, Cast, _all, attrs, _d, Finder, Found, host (+11 more)

### Community 35 - "cast_test.dart"
Cohesion: 0.08
Nodes (16): _antwort, Empfaenger, gestartet, letzte, log, main, medien, s (+8 more)

### Community 37 - "feedback.yml"
Cohesion: 0.06
Nodes (31): name, runs-on, steps, timeout-minutes, concurrency, group, ASC_ISSUER_ID, ASC_KEY_ID (+23 more)

### Community 38 - "iPhone-App zu TestFlight"
Cohesion: 0.08
Nodes (23): Abspielen auf, Bauen, Download, Downloads, Fernbedienung, Funktionen, Inhalt, Jellydroid für iPhone und Android (+15 more)

### Community 39 - "Downloads"
Cohesion: 0.20
Nodes (5): Download, .got, .id, Downloads, .used

### Community 42 - "VideoView"
Cohesion: 0.25
Nodes (3): VideoView, .layerClass, .playerLayer

### Community 43 - "Bilder"
Cohesion: 0.24
Nodes (5): Bild, .body, Bilder, .body, Color

### Community 44 - "Play"
Cohesion: 0.10
Nodes (5): Play, .active, .far, .inOutro, profil()

### Community 45 - "signieren.py"
Cohesion: 0.20
Nodes (8): api(), aufraeumen(), b64(), lauf(), marke(), merke(), signieren(), zeichne()

### Community 47 - "Jellyfin"
Cohesion: 0.12
Nodes (5): Jellyfin, .extra, .headers, .loggedIn, .u

### Community 48 - "meldung"
Cohesion: 0.20
Nodes (13): oeffneMitteilung(), Blatt, fragBlatt(), oeffne(), sende(), zeigeBlatt(), zeigeDetail(), zuDownloads() (+5 more)

### Community 49 - "analysis_options.yaml"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 51 - "Seite"
Cohesion: 0.08
Nodes (28): Huelle, .body, AnmeldenSeite, .body, DownloadsEinstellen, .body, EinstellungenSeite, LizenzenSeite (+20 more)

### Community 52 - "liquid.dart"
Cohesion: 0.02
Nodes (79): _ansicht, art, _bilder, build, child, _codec, createRenderObject, createState (+71 more)

### Community 53 - "testflight.yml"
Cohesion: 0.13
Nodes (15): APPLE_TEAM_ID, ASC_ISSUER_ID, ASC_KEY_ID, ASC_KEY_P8, jobs, testflight, env, if (+7 more)

### Community 54 - "Kasten"
Cohesion: 0.10
Nodes (28): .body, TvEinstellungen, .body, .body, .body, .body, .einstellungen, Auswahl (+20 more)

### Community 55 - "pruefen.yml"
Cohesion: 0.17
Nodes (11): concurrency, cancel-in-progress, group, env, FLUTTER, jobs, name, permissions (+3 more)

### Community 56 - "nur_iphone"
Cohesion: 0.15
Nodes (13): nur_iphone, test, default, description, type, on, pull_request, workflow_dispatch (+5 more)

### Community 57 - "Update"
Cohesion: 0.14
Nodes (9): Update, .fehler, .installed, .kann, .neu, .phase, .prozent, .st (+1 more)

### Community 58 - "Fern"
Cohesion: 0.08
Nodes (22): Fern, .art, .audio, .audios, .dur, .fehler, .ferner, .folge (+14 more)

### Community 60 - "Ic"
Cohesion: 0.15
Nodes (9): .hudbild, .body, .symbol, .body, Ic, .body, Form, Haken (+1 more)

### Community 61 - "integration_test/player_test.dart"
Cohesion: 0.10
Nodes (12): arten, fehler, main, oeffne, pos, server, stand, warte (+4 more)

### Community 62 - "Cast"
Cohesion: 0.07
Nodes (8): Cast, .active, .devices, .position, CastFrame, Finder, .found, Found

### Community 63 - "steps"
Cohesion: 0.27
Nodes (13): steps, TEIL, TEST, steps, steps, steps, steps, env (+5 more)

### Community 64 - ".sortierung"
Cohesion: 0.20
Nodes (8): AnfragenSeite, .body, MediathekSeite, .soll, SammlungSeite, .body, Sortieren, unterzeile()

### Community 65 - "Spieler.swift"
Cohesion: 0.29
Nodes (5): AVFoundation, AVKit, Videobild, Box, MediaPlayer

### Community 66 - "package:cupertino_ui/cupertino_ui.dart"
Cohesion: 0.07
Nodes (13): main, main, main, huelle, main, folge, main, main (+5 more)

### Community 75 - "android"
Cohesion: 0.29
Nodes (7): env, if, name, runs-on, timeout-minutes, ANDROID_AVD_HOME, android

### Community 76 - "ios"
Cohesion: 0.29
Nodes (7): if, name, outputs, runs-on, timeout-minutes, ios, teile

### Community 77 - "icons.dart"
Cohesion: 0.12
Nodes (11): _bilder, build, color, fertig, has, Ic, name, _p (+3 more)

### Community 78 - ".taste"
Cohesion: 0.21
Nodes (3): Pairing, Beruehrung, .body

### Community 79 - "List"
Cohesion: 0.12
Nodes (12): body, cleanUrl, code, cookies, enc, _http, HttpError, json (+4 more)

### Community 80 - "core/update.dart"
Cohesion: 0.07
Nodes (25): ab, _at, fehler, fertig, _gestartet, hoechste, kann, _latest (+17 more)

### Community 81 - "J"
Cohesion: 0.09
Nodes (16): J, .bool, .da, .int, .list, .map, .num, .str (+8 more)

### Community 82 - "with"
Cohesion: 0.33
Nodes (6): with, distribution, java-version, name, path, retention-days

### Community 84 - "View"
Cohesion: 0.08
Nodes (20): abspielen(), airplayGewaehlt(), chromecast(), GeraeteListe, gleicherFernseher(), hierWeiter(), starte(), wechsle() (+12 more)

### Community 85 - "seite"
Cohesion: 0.08
Nodes (30): seite(), .besetzung, .body, KontenSeite, .body, Profile, .body, .l (+22 more)

### Community 87 - "SwiftUI"
Cohesion: 0.09
Nodes (14): Mini, .body, Wurzel, .body, .body, Drossel, Fensterkopf, .body (+6 more)

### Community 88 - "Ziel"
Cohesion: 0.08
Nodes (24): ausrichten(), Vollbild, koppeln, laeuft, player, Wege, .blatt, Rollwunsch (+16 more)

### Community 89 - "Farben"
Cohesion: 0.15
Nodes (11): Dicke, fett, halb, mittel, normal, EnvironmentValues, .innen, Farben (+3 more)

### Community 91 - "pages/update.dart"
Cohesion: 0.08
Nodes (23): _alle, _anmelden, build, createState, _da, dispose, _fehler, _feld (+15 more)

### Community 92 - "Store"
Cohesion: 0.14
Nodes (9): .design, .token, .userId, .userName, .cookie, .userId, Store, .deviceId (+1 more)

### Community 93 - "Tv"
Cohesion: 0.15
Nodes (9): Tv, .allKeys, .connected, .id, .muted, .name, .on, .paired (+1 more)

### Community 94 - "_NativState"
Cohesion: 0.15
Nodes (12): Glasbild, _GlasbildState, GlasGruppe, _GlasGruppeState, _GlasrandState, GlasSchalter, _GlasSchalterState, GlasTabs (+4 more)

### Community 95 - "randvergleich.swift"
Cohesion: 0.14
Nodes (5): .farben, App, farbe(), Seite, UIKit

### Community 96 - "Fehler"
Cohesion: 0.36
Nodes (8): andereArt(), cleanUrl(), enc(), FalscherServer, Fehler, HttpError, Reply, send()

### Community 97 - "Seerr"
Cohesion: 0.19
Nodes (4): alle(), Seerr, .loggedIn, StreamService

### Community 98 - "Demo"
Cohesion: 0.21
Nodes (5): Abspielen, Demo, Seiten, Uebergang, XCTest

### Community 99 - "DetailSeite"
Cohesion: 0.08
Nodes (19): DetailSeite, .fehlt, Gemerkt, .kopf, .leute, .marken, .serieArt, .text (+11 more)

### Community 100 - "Data"
Cohesion: 0.16
Nodes (10): CryptoKit, derive(), hmac(), PairKey, .pub, pairKeys(), proofText(), same() (+2 more)

### Community 101 - "AppModell"
Cohesion: 0.13
Nodes (4): AppModell, .markedMissing, Wahlen, .qualities

### Community 102 - "Track"
Cohesion: 0.33
Nodes (3): .json, Track, .isImage

### Community 103 - "Klappe"
Cohesion: 0.13
Nodes (12): Ebene, EbenenSchluessel, EnvironmentValues, .listenebene, Klappe, .body, .breite, Liste (+4 more)

### Community 104 - "String"
Cohesion: 0.16
Nodes (5): .offen, frist(), leitung(), TvError, .p

### Community 105 - "FunktionenSeite"
Cohesion: 0.15
Nodes (10): FunktionenSeite, .body, Stand, Textfeld, .body, UpdateHinweis, .body, UpdateSeite (+2 more)

### Community 107 - ".body"
Cohesion: 0.17
Nodes (11): Beispielbild, .body, EntdeckenSeite, Block, .bloecke, SucheSeite, .body, Genre (+3 more)

### Community 108 - "SpielerTests"
Cohesion: 0.17
Nodes (5): hex(), roh(), SpielerTests, Jellydroid, Testing

### Community 109 - "store.dart"
Cohesion: 0.10
Nodes (13): deviceId, init, json, _mobile, prefs, randomBytes, randomId, _rnd (+5 more)

### Community 111 - "Blattrahmen"
Cohesion: 0.25
Nodes (5): SeerrPasswort, .body, Blattrahmen, .kopf, .schirm

### Community 112 - "TvPlayer"
Cohesion: 0.10
Nodes (19): TvPlayer, .audio, .audios, .duration, .episode, .error, .itemId, .line (+11 more)

### Community 114 - "Foundation"
Cohesion: 0.21
Nodes (5): Foundation, Optional, Network, Observation, Security

### Community 116 - "feedback.py"
Cohesion: 0.25
Nodes (11): apple(), b64(), bekannte(), geheim(), github(), hole(), kurz(), main() (+3 more)

### Community 117 - ".zeile"
Cohesion: 0.23
Nodes (5): DownloadListe, .body, Speicher, .body, .body

### Community 118 - "String"
Cohesion: 0.43
Nodes (3): AnmeldeForm, .body, .form

### Community 119 - "Einrichtung"
Cohesion: 0.21
Nodes (8): EinrichtenSeite, .inhalt, .uebernommen, .unten, Einrichtung, Schritte, .body, seerrAnmelden()

### Community 120 - "Notify"
Cohesion: 0.22
Nodes (3): BackgroundTasks, Notify, UserNotifications

### Community 121 - "Fenster"
Cohesion: 0.13
Nodes (8): AltesBlatt, Fenster, .breite, .oben, .szene, .unten, .wurzel, View

### Community 123 - "SceneDelegate"
Cohesion: 0.17
Nodes (3): SceneDelegate, Vorfuehrung, .an

### Community 124 - "Wurzelrahmen"
Cohesion: 0.17
Nodes (8): Wurzelrahmen, .childForHomeIndicatorAutoHidden, .childForStatusBarHidden, .childForStatusBarStyle, .dunkel, .preferredStatusBarStyle, .prefersHomeIndicatorAutoHidden, .prefersStatusBarHidden

### Community 125 - "TvWahl"
Cohesion: 0.19
Nodes (10): Codefeld, .body, Fund, TvWahl, .body, .liste, .meldungstext, .tasten (+2 more)

### Community 126 - "Sicht"
Cohesion: 0.29
Nodes (3): Kamera, Sicht, .layerClass

### Community 127 - "testflight.yml"
Cohesion: 0.18
Nodes (10): concurrency, group, defaults, run, name, on, workflow_dispatch, permissions (+2 more)

### Community 128 - "Einrichten.swift"
Cohesion: 0.27
Nodes (5): Ecken, kontenVomFernseher(), koppelFehler(), koppeln(), koppelnMit()

### Community 131 - ".stoss"
Cohesion: 0.22
Nodes (6): .body, ScanSeite, Haptik, Grund, .body, .body

### Community 132 - "iosTest"
Cohesion: 0.22
Nodes (9): name, needs, runs-on, strategy, timeout-minutes, iosTest, teil, fail-fast (+1 more)

### Community 134 - "Meldungen"
Cohesion: 0.28
Nodes (3): Meldungen, Bild, .body

### Community 136 - "Ereignis"
Cohesion: 0.25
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

### Community 144 - "InheritedWidget"
Cohesion: 0.50
Nodes (3): _Innen, _InGruppe, Design

### Community 151 - "srt.dart"
Cohesion: 0.18
Nodes (8): at, end, parse, Srt, _tags, text, _time, Zeitzeile

### Community 152 - ".weich"
Cohesion: 0.33
Nodes (3): .body, Zeit, .ruhig

### Community 154 - "Farben.swift"
Cohesion: 0.22
Nodes (6): .body, FarbenSchluessel, InnenSchluessel, Mass, AufGlas, ReiterSchluessel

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
- **1368 isolated node(s):** `XCTest`, `.active`, `.position`, `.id`, `.got` (+1363 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1899 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **41 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `PlayerSeite` connect `View` to `View`, `Kasten`, `Ic`, `SwiftUI`?**
  _High betweenness centrality (0.195) - this node is a cross-community bridge._
- **Are the 6 inferred relationships involving `J` (e.g. with `.start()` and `.markedMissing`) actually correct?**
  _`J` has 6 INFERRED edges - model-reasoned connections that need verification._
- **What connects `XCTest`, `.active`, `.position` to the rest of the system?**
  _1368 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `bausteine.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.011772819072952072 - nodes in this community are weakly interconnected._
- **Why does `Untertitelbild` connect `View` to `View`?**
  _High betweenness centrality (0.114) - this node is a cross-community bridge._
- **Should `tv.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.0273972602739726 - nodes in this community are weakly interconnected._
- **Why does `J` connect `J` to `Media`, `Downloads`, `Jellyfin`, `Kasten`, `Update`, `Cast`, `.items`, `.taste`, `Fehler`, `Seerr`, `AppModell`, `String`, `FunktionenSeite`, `TvPlayer`, `Notify`, `SceneDelegate`, `.json`?**
  _High betweenness centrality (0.102) - this node is a cross-community bridge._