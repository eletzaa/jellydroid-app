# iPhone-App zu TestFlight

Der Upload läuft über GitHub, ein Mac ist nicht nötig. Die Schritte 1 bis 4 sind einmalig.

## 1. App-ID anlegen

Voraussetzung ist eine bezahlte Mitgliedschaft im Apple Developer Program.

[Identifiers](https://developer.apple.com/account/resources/identifiers/list) öffnen, `+`, „App IDs“, „App“:

- Description: `Jellydroid`
- Bundle ID: „Explicit“, `de.jellydroid.app`
- Capabilities: nichts ankreuzen

## 2. App in App Store Connect anlegen

[Apps](https://appstoreconnect.apple.com/apps) öffnen, `+`, „Neue App“:

- Plattform: iOS
- Name: `Jellydroid`. Ist er vergeben, einen anderen nehmen. Unter dem Symbol auf dem iPhone steht trotzdem „Jellydroid“
- Sprache: Deutsch
- Bundle-ID: `de.jellydroid.app`
- SKU: `jellydroid`
- Benutzerzugriff: Vollzugriff

Fehlt der Knopf, ist unter „Geschäftliches“ noch ein Vertrag zu bestätigen.

## 3. API-Schlüssel

[Benutzer und Zugriff, Integrationen](https://appstoreconnect.apple.com/access/integrations/api) öffnen und unter „Teamschlüssel“ einen Schlüssel mit der Rolle **Admin** erstellen. Mit einer kleineren Rolle darf der Workflow kein Verteilungszertifikat benutzen. Die `.p8`-Datei lässt sich nur einmal laden.

Gibt es schon einen Admin-Schlüssel samt `.p8`-Datei, passt er auch hier.

## 4. Secrets eintragen

Im Repository unter [Settings, Secrets and variables, Actions](https://github.com/eletzaa/jellydroidtv/settings/secrets/actions):

| Name | Inhalt |
|---|---|
| `APPLE_TEAM_ID` | Team-ID aus [Membership](https://developer.apple.com/account#MembershipDetailsCard), zehn Zeichen |
| `ASC_KEY_ID` | Schlüssel-ID aus Schritt 3 |
| `ASC_ISSUER_ID` | Aussteller-ID, steht über der Schlüsselliste |
| `ASC_KEY_P8` | ganzer Inhalt der `.p8`-Datei, mit der ersten und letzten Zeile |

Die Werte gehören nur in diese Secrets, nicht in Dateien oder Nachrichten.

## 5. Hochladen

Der Workflow muss auf `main` liegen. Dann [Handy-App zu TestFlight](https://github.com/eletzaa/jellydroidtv/actions/workflows/handy-testflight.yml) öffnen und „Run workflow“ drücken. Die Build-Nummer zählt von selbst hoch, die Version steht in `pubspec.yaml`.

## 6. Testen

In App Store Connect bei der App unter „TestFlight“ mit `+` neben „Interne Tests“ eine Gruppe anlegen, die automatische Verteilung einschalten und dich hinzufügen. Interne Tester brauchen keine Prüfung durch Apple. Danach erscheint die App in [TestFlight](https://apps.apple.com/app/testflight/id899247664) auf dem iPhone. Ein Build läuft 90 Tage.

## Wenn der Upload scheitert

- „Es fehlen Secrets“: Schritt 4.
- „Cloud signing permission error“: Der Schlüssel hat nicht die Rolle Admin.
- „No suitable application records were found“: Schritt 2 fehlt oder die Bundle-ID ist eine andere.
- Sonst liegt am Lauf das Artefakt `testflight-logs`.

## Vor einer Veröffentlichung im App Store

Die App verschlüsselt die Verbindung zum Fernseher selbst (AES, ECDH). In `Info.plist` steht `ITSAppUsesNonExemptEncryption` auf `false`. Vor der Veröffentlichung prüfen, ob Apple dafür Angaben verlangt.
