# Jellydroid für iPhone und Android

Eigene App für Filme und Serien aus Jellyfin, mit eigenem Player, Downloads, Anfragen über Seerr und Fernbedienung für den [Jellydroid-Fernseher](https://github.com/eletzaa/jellydroidtv). Ein Code für beide Systeme, gebaut mit Flutter.

## Download

**[Jellydroid für Android herunterladen](https://github.com/eletzaa/jellydroid-app/raw/main/ausgabe/Jellydroid.apk)** (APK, 44 MB)

| Ordner | Inhalt |
|---|---|
| `lib/core` | Jellyfin, Seerr, Fernseher, Chromecast, Downloads, Mitteilungen |
| `lib/player` | Ablauf der Wiedergabe, Untertitel, Kanal zum Player des Systems |
| `lib/pages` | Seiten der App |
| `lib/ui` | Farben, Maße und Bausteine der Oberfläche. Neue Seiten nehmen nur diese |
| `ios/Runner/Player.swift` | Player am iPhone (AVPlayer, AirPlay, Bild in Bild) |
| `android/…/PlayerBridge.kt` | Player auf Android (Media3 ExoPlayer) |
| `integration_test` | Player-Test mit echten Dateien, läuft auf GitHub in Simulator und Emulator |

## Bauen

Flutter 3.50.4, danach:

- Tests: `flutter analyze && flutter test`
- Android: `flutter build apk --release --target-platform android-arm64`. Signiert mit demselben Schlüssel wie der Launcher, siehe [BAUEN.md](https://github.com/eletzaa/jellydroidtv/blob/main/BAUEN.md)
- iPhone: `flutter build ios` auf einem Mac oder über GitHub, siehe [TESTFLIGHT.md](TESTFLIGHT.md)

## Lizenz

GPL-3.0, siehe [LICENSE](LICENSE). Die Schrift Inter steht unter der SIL Open Font License (`assets/schrift/OFL.txt`).
