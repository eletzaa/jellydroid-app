# Jellydroid für iPhone und Android

Eigene App für Filme und Serien aus Jellyfin, mit eigenem Player, Downloads, Anfragen über Seerr und Fernbedienung für den [Jellydroid-Fernseher](https://github.com/eletzaa/jellydroidtv). Ein Code für beide Systeme, gebaut mit Flutter.

<p>
  <img src="docs/bilder/start.webp" width="32%" alt="Start">
  <img src="docs/bilder/entdecken.webp" width="32%" alt="Entdecken">
  <img src="docs/bilder/mediathek.webp" width="32%" alt="Mediathek">
</p>

## Download

**[Jellydroid für Android herunterladen](https://github.com/eletzaa/jellydroid-app/raw/main/ausgabe/Jellydroid.apk)** (APK, 44 MB)

Die App braucht Android 8 oder iOS 18 und einen eigenen Jellyfin-Server. Seerr und der Jellydroid-Fernseher sind optional.

## Funktionen

### Start, Entdecken und Mediathek

Start zeigt Weiterschauen, die nächsten Folgen und Neues aus der Mediathek. Entdecken mischt Trends aus Seerr mit Genres aus Jellyfin. In der Mediathek liegen Filme, Serien, Sammlungen, Merkliste und Downloads. Die Detailseite nennt Auflösung und Tonformat, führt durch die Staffeln und öffnet den Trailer. Titel lassen sich merken und als gesehen markieren. Serien lädst du ganz, die nächsten drei Folgen oder einzeln ausgewählt.

### Suchen und Anfragen

Die Suche findet Filme, Serien und Personen in Jellyfin und Seerr. Was fehlt, wird angefragt, Serien nach Staffeln und Filme in 1080p oder 4K. „Deine Anfragen“ zeigt, wie weit jede Anfrage ist.

<p>
  <img src="docs/bilder/detail.webp" width="32%" alt="Detailseite einer Serie">
  <img src="docs/bilder/suche.webp" width="32%" alt="Suche">
  <img src="docs/bilder/anfragen.webp" width="32%" alt="Staffeln anfragen">
</p>

### Player

Der Player spielt direkt ab, wenn das Handy das Format kann, und lässt sonst den Server umwandeln. Tonspur, Untertitel, Qualität, Tempo, Zoom, Ton-Verzögerung und Sleeptimer sind dabei, ebenso Intro überspringen, nächste Folge und Bild in Bild. Der Fortschritt geht zurück an Jellyfin.

![Player](docs/bilder/player.webp)

### Downloads

Filme und Folgen lassen sich im Original, in 1080p oder 720p laden und ohne Internet ansehen. Bei Serien lädt die App auf Wunsch die nächsten drei Folgen nach und löscht gesehene. Die Stelle meldet sie an Jellyfin, sobald wieder eine Verbindung besteht.

### Abspielen auf

Filme und Serien laufen auf dem Handy, auf dem Jellydroid-Fernseher oder auf einem Chromecast, am iPhone auch über AirPlay. Beim Wechsel geht es an derselben Stelle weiter.

<p>
  <img src="docs/bilder/downloads.webp" width="32%" alt="Downloads">
  <img src="docs/bilder/abspielen-auf.webp" width="32%" alt="Gerät wählen">
  <img src="docs/bilder/laeuft.webp" width="32%" alt="Wiedergabe am Fernseher">
</p>

### Fernbedienung

Ein QR-Code oder ein Code am Fernseher koppelt die App mit Jellydroid, danach läuft alles verschlüsselt im Heimnetz. Gesteuert wird mit Wischfeld oder Tasten, dazu kommen Lautstärke, Ein und Aus, Eingangsquelle, Apps und eine Tastatur zum Schreiben am Fernseher. Die Konten für Jellyfin und Seerr übernimmt die App auf Wunsch vom Fernseher.

Gibt es eine neue Version für den Fernseher, zeigt die App das an und startet das Update. Neue Funktionen richtet man danach direkt in der App ein. Das geht ab Jellydroid V1.31.

<p>
  <img src="docs/bilder/fernseher.webp" width="32%" alt="Fernbedienung">
</p>

### Oberfläche

Am iPhone bestehen Leiste, Knöpfe und Schalter ab iOS 26 aus Apples Liquid Glass. Das Design ist dunkel, hell oder folgt dem System. Mitteilungen gibt es auf Wunsch, wenn eine Anfrage verfügbar ist, eine neue Folge da ist oder ein Download fertig ist.

Die Bilder zeigen die echte App im iPhone-Simulator mit Platzhaltern statt echter Filme. Sie entstehen mit dem Ablauf „Bilder“ aus `tool/bilder.dart`.

## Inhalt

| Ordner | Inhalt |
|---|---|
| `iphone` | iPhone-App in SwiftUI mit Xcode-Projekt, Tests und Prüfungen im Simulator |
| `lib/core` | Android-App (Flutter): Jellyfin, Seerr, Fernseher, Chromecast, Downloads, Mitteilungen |
| `lib/player` | Ablauf der Wiedergabe, Untertitel, Kanal zum Player des Systems |
| `lib/pages` | Seiten der App |
| `lib/ui` | Farben, Maße und Bausteine der Oberfläche. Neue Seiten nehmen nur diese |
| `android/…/PlayerBridge.kt` | Player auf Android (Media3 ExoPlayer) |
| `integration_test` | Player-Test mit echten Dateien, läuft auf GitHub im Emulator |
| `docs/bilder` | Screenshots für dieses README |

## Bauen

Flutter 3.50.4, danach:

- Tests: `flutter analyze && flutter test`
- Android: `flutter build apk --release --target-platform android-arm64`. Signiert mit demselben Schlüssel wie der Launcher, siehe [BAUEN.md](https://github.com/eletzaa/jellydroidtv/blob/main/BAUEN.md)
- iPhone: `iphone/Jellydroid.xcodeproj` in Xcode 26 öffnen oder über GitHub bauen, siehe [TESTFLIGHT.md](TESTFLIGHT.md)

## Lizenz

GPL-3.0, siehe [LICENSE](LICENSE). Die Schrift Inter steht unter der SIL Open Font License (`assets/schrift/OFL.txt`).
