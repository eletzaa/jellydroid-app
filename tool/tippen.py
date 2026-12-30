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
for n in ['zurueck', 'cast', 'chip', 'breit', 'neutral', 'klapp', 'laden', 'schalter']:
    vor = stand()['zahl'].get(n, 0)
    lauf('cliclick', 'c:' + punkt(n))
    time.sleep(1.2)
    n1 = stand()['zahl'].get(n, 0) - vor
    lauf('cliclick', 'c:' + (punkt(n, 160) if n == 'schalter' else punkt(n)))
    time.sleep(1.2)
    n2 = stand()['zahl'].get(n, 0) - vor - n1
    print('TIPP', n, n1, n2)
    if (n1, n2) != (1, 1): schlecht.append(n)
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
# Schnell am Knopf ziehen rollt die Seite und löst nichts aus
vor, r = stand()['zahl'].get('breit', 0), stand()['rolle']
lauf('cliclick', '-e', '1', 'dd:' + punkt('breit'), *['dm:' + punkt('breit', 0, -d) for d in range(12, 170, 12)], 'du:' + punkt('breit', 0, -168))
time.sleep(1.5)
print('ROLLEN', stand()['rolle'] - r, 'Tipps', stand()['zahl'].get('breit', 0) - vor)
if stand()['rolle'] - r < 40 or stand()['zahl'].get('breit', 0) != vor: schlecht.append('rollen')
bild('tipp-nachher')
print('SCHLECHT' if schlecht else 'ALLES GUT', schlecht)
sys.exit(bool(schlecht))
