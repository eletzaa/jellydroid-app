#!/usr/bin/env python3
"""Fotografiert die Szenen aus tool/bilder.dart im Simulator und schreibt sie als WebP. Aufruf: bilder.py <Simulator-ID> <Ordner>"""
import base64, pathlib, subprocess, sys, time
from PIL import Image

sim, ordner = sys.argv[1], pathlib.Path(sys.argv[2])
ordner.mkdir(parents=True, exist_ok=True)
lauf = lambda *a: subprocess.run(a, check=True, capture_output=True, text=True).stdout.strip()
szene = pathlib.Path(lauf('xcrun', 'simctl', 'get_app_container', sim, 'de.jellydroid.app', 'data')) / 'Documents/szene.txt'
schluss = time.time() + 600
while time.time() < schluss:
    name = szene.read_text().strip() if szene.exists() else ''
    if not name:
        time.sleep(.1)
        continue
    if name == 'ende':
        sys.exit()
    roh = ordner / 'roh.png'
    # Ecken wie am Gerät, außerhalb durchsichtig
    lauf('xcrun', 'simctl', 'io', sim, 'screenshot', '--mask=alpha', str(roh))
    szene.unlink()
    b = Image.open(roh).convert('RGBA')
    # Der Player läuft quer, das Bildschirmfoto bleibt hochkant
    if name == 'player':
        b = b.rotate(90, expand=True)
    b.thumbnail((1500, 1500))
    b.save(ordner / f'{name}.webp', quality=86, method=6)
    # Artefakte sind nicht überall ladbar, das Log schon
    print('BILD', name, b.size, base64.b64encode((ordner / f'{name}.webp').read_bytes()).decode(), flush=True)
sys.exit('Die App ist nicht bis zum Ende gekommen')
