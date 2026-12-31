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

[Benutzer und Zugriff, Integrationen](https://appstoreconnect.apple.com/access/integrations/api) öffnen und unter „Teamschlüssel“ einen Schlüssel mit der Rolle **Admin** erstellen. Mit einer kleineren Rolle darf der Workflow kein Verteilungszertifikat anlegen. Die `.p8`-Datei lässt sich nur einmal laden.

Gibt es schon einen Admin-Schlüssel samt `.p8`-Datei, passt er auch hier.

## 4. Secrets eintragen

Im Repository unter [Settings, Secrets and variables, Actions](https://github.com/eletzaa/jellydroid-app/settings/secrets/actions):

| Name | Inhalt |
|---|---|
| `APPLE_TEAM_ID` | Team-ID aus [Membership](https://developer.apple.com/account#MembershipDetailsCard), zehn Zeichen |
| `ASC_KEY_ID` | Schlüssel-ID aus Schritt 3 |
| `ASC_ISSUER_ID` | Aussteller-ID, steht über der Schlüsselliste |
| `ASC_KEY_P8` | ganzer Inhalt der `.p8`-Datei, mit der ersten und letzten Zeile |

Die Werte gehören nur in diese Secrets, nicht in Dateien oder Nachrichten.

## 5. Hochladen

Der Workflow muss auf `main` liegen. Dann [TestFlight](https://github.com/eletzaa/jellydroid-app/actions/workflows/testflight.yml) öffnen und „Run workflow“ drücken. Die Build-Nummer zählt von selbst hoch, die Version steht als `MARKETING_VERSION` in `iphone/Jellydroid.xcodeproj`.

Der Workflow legt bei jedem Lauf ein eigenes Verteilungszertifikat an und widerruft es danach. Die Signatur von Xcode lehnt Apple ab, solange im Teamnamen ein Umlaut steht ([Apple-Forum](https://developer.apple.com/forums/thread/843700)).

## 6. Testen

In App Store Connect bei der App unter „TestFlight“ mit `+` neben „Interne Tests“ eine Gruppe anlegen, die automatische Verteilung einschalten und dich hinzufügen. Interne Tester brauchen keine Prüfung durch Apple. Danach erscheint die App in [TestFlight](https://apps.apple.com/app/testflight/id899247664) auf dem iPhone. Ein Build läuft 90 Tage.

## Rückmeldungen und Abstürze

Der Ablauf „TestFlight-Feedback“ sieht alle drei Stunden bei Apple nach und legt für jede neue Meldung ein Issue mit dem Label `testflight` an, mit Gerät, Build und abgestürztem Thread. Das Repository ist öffentlich, deshalb stehen Texte und Screenshots der Tester nur in App Store Connect. Sofort abrufen: Actions, „TestFlight-Feedback“, Run workflow.

## Wenn der Upload scheitert

- „Es fehlen Secrets“: Schritt 4.
- „Cloud signing permission error“: Der Schlüssel hat nicht die Rolle Admin.
- „No suitable application records were found“: Schritt 2 fehlt oder die Bundle-ID ist eine andere.
- Bricht ein Lauf vor „Zertifikat widerrufen“ ganz ab, bleibt sein Zertifikat unter [Certificates](https://developer.apple.com/account/resources/certificates/list) stehen und lässt sich dort widerrufen.
- Sonst steht der Grund im Log des Laufs.

## Vor einer Veröffentlichung im App Store

Die App verschlüsselt die Verbindung zum Fernseher selbst (AES, ECDH). In `Info.plist` steht `ITSAppUsesNonExemptEncryption` auf `false`. Vor der Veröffentlichung prüfen, ob Apple dafür Angaben verlangt.
