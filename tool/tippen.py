#!/usr/bin/env python3
"""Klickt im Simulator auf echte Punkte und vergleicht, was die App gezählt hat. Aufruf: tippen.py <Simulator-ID> <Bildordner>"""
import base64, json, pathlib, subprocess, sys, time

sim, ordner = sys.argv[1], pathlib.Path(sys.argv[2])
lauf = lambda *a: subprocess.run(a, check=True, capture_output=True, text=True).stdout.strip()
daten = pathlib.Path(lauf('xcrun', 'simctl', 'get_app_container', sim, 'de.jellydroid.app', 'data')) / 'Documents/tippen.json'
stand = lambda: json.loads(daten.read_text())
skript = 'tell application "System Events" to tell process "Simulator" to get {position, size} of window 1'
x, y, b, h = [int(v) for v in lauf('osascript', '-e', skript).replace(' ', '').split(',')]
s = stand()
mass = b / s['groesse'][0]
oben = h - s['groesse'][1] * mass
print('Fenster', x, y, b, h, 'Maßstab', mass, 'Titelleiste', oben)


def bild(n):
    p = ordner / f'{n}.png'
    lauf('xcrun', 'simctl', 'io', sim, 'screenshot', str(p))
    lauf('sips', '-Z', '1100', '-s', 'format', 'jpeg', str(p), '--out', str(ordner / 'k.jpg'))
    print('BILD', n, base64.b64encode((ordner / 'k.jpg').read_bytes()).decode())


def punkt(n, dx=0, dy=0):
    px, py = stand()['orte'][n]
    return f'{round(x + (px + dx) * mass)},{round(y + oben + (py + dy) * mass)}'


lauf('screencapture', '-x', str(ordner / 'schirm.png'))
schlecht = []
bild('tipp-vorher')
# Der erste Klick holt nur das Fenster nach vorn
lauf('cliclick', 'c:' + punkt('breit', 0, 330))
time.sleep(2)
alle = ['zurueck', 'cast', 'chip', 'breit', 'neutral', 'klapp', 'laden', 'schalter']
# Die erste Runde zählt nicht: Kurz nach dem Start gehen im Simulator Klicks verloren
for runde, n in [(r, n) for r in (1, 2) for n in alle]:
    vor = stand()['zahl'].get(n, 0)
    lauf('cliclick', 'c:' + punkt(n))
    time.sleep(1.2)
    n1 = stand()['zahl'].get(n, 0) - vor
    lauf('cliclick', 'c:' + (punkt(n, 160) if n == 'schalter' else punkt(n)))
    time.sleep(1.2)
    n2 = stand()['zahl'].get(n, 0) - vor - n1
    print('TIPP', runde, n, n1, n2, time.strftime('%X'))
    if runde == 2 and n1 + n2 != 2: schlecht.append(n)
# Gleich viele Klicks auf einen Knopf zum Vergleich: Fehlen auch dort welche, liegt es am Simulator
for n, dx in [('neutral', 0), ('schalter', 160)]:
    folge = []
    for _ in range(8):
        vor = stand()['zahl'].get(n, 0)
        lauf('cliclick', 'c:' + punkt(n, dx))
        time.sleep(1.2)
        folge.append(stand()['zahl'].get(n, 0) - vor)
    print('SCHALTER' if dx else 'VERGLEICH', sum(folge), 'von 8', folge)
    if dx and folge != [1] * 8: schlecht.append('schalter 8')
for n in ['zurueck', 'breit', 'neutral', 'halten']:
    vor = stand()['zahl'].get(n, 0)
    p = punkt(n)
    lauf('cliclick', 'dd:' + p)
    time.sleep(.9)
    bild('druck-' + n)
    lauf('cliclick', 'du:' + p)
    time.sleep(1)
    print('HALTEN', n, stand()['zahl'].get(n, 0) - vor)
    if stand()['zahl'].get(n, 0) - vor != 1: schlecht.append('halten ' + n)
# Zum Nachbarn ziehen: Auf den Bildern fließen beide Knöpfe ineinander
for n, dx in [('chip', 60), ('halten', 60), ('laden', -60)]:
    vor = stand()['zahl'].get(n, 0)
    lauf('cliclick', '-w', '40', 'dd:' + punkt(n), 'w:400', *['dm:' + punkt(n, dx * i // 8) for i in range(1, 9)])
    time.sleep(.5)
    bild('zug-' + n)
    lauf('cliclick', 'du:' + punkt(n, dx))
    time.sleep(1)
    print('ZUG', n, 'Tipps', stand()['zahl'].get(n, 0) - vor)
# Seitenwechsel in Zeitlupe: Auf den Bildern dürfen keine Streifen fehlen
for w in ['weiter', 'raus']:
    lauf('cliclick', 'c:' + punkt(w))
    for i in range(4):
        time.sleep(.5)
        lauf('xcrun', 'simctl', 'io', sim, 'screenshot', str(ordner / f'{w}{i}.png'))
    time.sleep(7)
    for i in range(4):
        p = ordner / f'{w}{i}.png'
        lauf('sips', '-Z', '1100', '-s', 'format', 'jpeg', str(p), '--out', str(ordner / 'k.jpg'))
        print('BILD', f'{w}{i}', base64.b64encode((ordner / 'k.jpg').read_bytes()).decode())
    bild(w + '-fertig')
# Schnell am Knopf ziehen rollt die Seite und löst nichts aus. Zum Vergleich daneben, wo kein Knopf ist
for n, (dx, dy) in {'daneben': (0, 330), 'knopf': (0, 0)}.items():
    vor, r = stand()['zahl'].get('breit', 0), stand()['rolle']
    ziel = [punkt('breit', dx, dy - d) for d in range(25, 176, 25)]
    t = time.time()
    lauf('cliclick', '-w', '20', 'dd:' + punkt('breit', dx, dy), *['dm:' + z for z in ziel], 'du:' + ziel[-1])
    t = time.time() - t
    time.sleep(1.5)
    weg, tipps = stand()['rolle'] - r, stand()['zahl'].get('breit', 0) - vor
    print('ROLLEN', n, round(weg), 'Tipps', tipps, 'Dauer', round(t, 2))
    if weg < 40 or tipps: schlecht.append('rollen ' + n)
    if n == 'daneben':
        ziel = [punkt('breit', dx, 330 + d) for d in range(25, 176, 25)]
        lauf('cliclick', 'dd:' + punkt('breit', dx, 330), *['dm:' + z for z in ziel], 'du:' + ziel[-1])
        time.sleep(1.5)
bild('tipp-nachher')
print('SCHLECHT' if schlecht else 'ALLES GUT', schlecht)
sys.exit(bool(schlecht))
