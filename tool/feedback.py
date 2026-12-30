#!/usr/bin/env python3
"""Holt Abstürze und Rückmeldungen aus TestFlight und legt für jede neue ein Issue an.

Das Repository ist öffentlich: Name, E-Mail, Text und Bilder der Tester bleiben bei Apple. Welche Meldung schon da ist, steht als Kennung im Issue.
"""
import base64, json, os, pathlib, re, secrets, subprocess, sys, time, urllib.error, urllib.request

APP, REPO = 'de.jellydroid.app', os.environ['GITHUB_REPOSITORY']


def b64(b):
    return base64.urlsafe_b64encode(b).rstrip(b'=').decode()


def marke():
    jetzt = int(time.time())
    teile = [{'alg': 'ES256', 'kid': os.environ['ASC_KEY_ID'], 'typ': 'JWT'},
             {'iss': os.environ['ASC_ISSUER_ID'], 'iat': jetzt - 30, 'exp': jetzt + 900, 'aud': 'appstoreconnect-v1'}]
    text = '.'.join(b64(json.dumps(t).encode()) for t in teile)
    der = subprocess.run(['openssl', 'dgst', '-sha256', '-sign', f'{os.environ["RUNNER_TEMP"]}/key.p8'], input=text.encode(), check=True, stdout=subprocess.PIPE).stdout
    # DER mit zwei Zahlen in 2 x 32 Byte
    n = 4 + der[3]
    zahlen = der[4:n], der[n + 2:n + 2 + der[n + 1]]
    return f'{text}.{b64(b"".join(z.lstrip(bytes(1)).rjust(32, bytes(1)) for z in zahlen))}'


def hole(url, kopf, art='GET', daten=None, leer=()):
    r = urllib.request.Request(url, method=art, data=None if daten is None else json.dumps(daten).encode(), headers=kopf)
    try:
        with urllib.request.urlopen(r, timeout=60) as a:
            return json.loads(a.read() or b'null')
    except urllib.error.HTTPError as e:
        if e.code in leer:
            return None
        sys.exit(f'::error::{art} {url.split("?")[0]}: {e.code} {e.read().decode()[:400]}')


def apple(weg, leer=()):
    return hole(f'https://api.appstoreconnect.apple.com/v1/{weg}', {'Authorization': f'Bearer {MARKE}'}, leer=leer)


def github(weg, art='GET', daten=None, leer=()):
    kopf = {'Authorization': f'Bearer {os.environ["GH_TOKEN"]}', 'Accept': 'application/vnd.github+json', 'Content-Type': 'application/json'}
    return hole(f'https://api.github.com/repos/{REPO}/{weg}', kopf, art, daten, leer)


def bekannte():
    ids, seite = set(), 1
    while True:
        teil = github(f'issues?state=all&labels=testflight&per_page=100&page={seite}')
        for i in teil:
            ids.update(re.findall(r'<!-- testflight:(\S+) -->', i['body'] or ''))
        if len(teil) < 100:
            return ids
        seite += 1


def kurz(log):
    """Kopf des Berichts und der abgestürzte Thread."""
    kopf = re.findall(r'^(?:Exception|Termination|Triggered|Application Specific|Last Exception).*$', log, re.M)
    thread = re.search(r'^Thread \d+(?: name:.*)?(?:\nThread \d+)? Crashed:.*?(?=\n\s*\n|\Z)', log, re.M | re.S)
    return '\n'.join(kopf + ['', *(thread[0].splitlines()[:40] if thread else [])]).strip()


def melde(app, art, d, builds):
    a, kennung = d['attributes'], d['id']
    build = builds.get(((d['relationships'].get('build') or {}).get('data') or {}).get('id'), '?')
    absturz = art == 'Crash'
    zeilen = [f'**Build:** {build}', f'**Gerät:** {a.get("deviceModel")}, iOS {a.get("osVersion")}', f'**Zeit:** {a.get("createdDate")}']
    if a.get('appUptimeInMilliseconds') is not None:
        zeilen.append(f'**Laufzeit der App:** {a["appUptimeInMilliseconds"] / 1000:.0f} s')
    teile = ['  \n'.join(zeilen)]
    if absturz:
        log = ((apple(f'betaFeedbackCrashSubmissions/{kennung}/crashLog', leer=(404,)) or {}).get('data') or {}).get('attributes', {}).get('logText')
        if log:
            teile.append(f'```\n{kurz(log)[:20000].replace("```", "")}\n```')
        else:
            teile.append('Apple liefert zu diesem Absturz keinen Bericht.')
    if (a.get('comment') or '').strip() or a.get('screenshots'):
        teile.append(f'Text und Bilder stehen nur in [App Store Connect](https://appstoreconnect.apple.com/apps/{app}/testflight/{"crashes" if absturz else "screenshots"}).')
    teile.append(f'<!-- testflight:{kennung} -->')
    titel = f'{a.get("deviceModel")}, iOS {a.get("osVersion")}'
    i = github('issues', 'POST', {'title': f'{"Absturz" if absturz else "Feedback"} (Build {build}): {titel}', 'body': '\n\n'.join(teile), 'labels': ['testflight', 'absturz'] if absturz else ['testflight']})
    print(f'Issue {i["number"]}: {art} {kennung}')


def stand(app):
    """Schreibt den Stand der letzten Builds bei Apple ins Log."""
    d = apple(f'builds?filter[app]={app}&sort=-uploadedDate&limit=3&include=buildBetaDetail&fields[builds]=version,processingState,uploadedDate,buildBetaDetail')
    beta = {x['id']: x['attributes']['internalBuildState'] for x in d.get('included', [])}
    for b in d['data']:
        a, r = b['attributes'], (b['relationships'].get('buildBetaDetail') or {}).get('data')
        print(f"STAND Build {a['version']}: {a['processingState']}, intern {beta.get(r['id']) if r else '-'}, {a['uploadedDate']}")


def geheim(app):
    """Schreibt Texte, Bilder und Absturzberichte verschlüsselt ins Log. Nur wer den Lauf gestartet hat, kann sie lesen."""
    ordner = pathlib.Path(os.environ['RUNNER_TEMP']) / 'geheim'
    ordner.mkdir()
    for art in ('Crash', 'Screenshot'):
        r = apple(f'apps/{app}/betaFeedback{art}Submissions?include=build&sort=-createdDate&limit=20')
        builds = {x['id']: x['attributes']['version'] for x in r.get('included', []) if x['type'] == 'builds'}
        for d in r['data']:
            a, k = d['attributes'], d['id']
            text = [f'{art} {k}', f"Build {builds.get(((d['relationships'].get('build') or {}).get('data') or {}).get('id'), '?')}", str(a.get('createdDate')), str(a.get('deviceModel')), a.get('comment') or '']
            if art == 'Crash':
                log = ((apple(f'betaFeedbackCrashSubmissions/{k}/crashLog', leer=(404,)) or {}).get('data') or {}).get('attributes', {}).get('logText')
                text.append(log or 'Kein Bericht')
            (ordner / f'{k}.txt').write_text('\n'.join(text))
            for n, b in enumerate(a.get('screenshots') or [], 1):
                with urllib.request.urlopen(b['url'], timeout=60) as q:
                    (ordner / f'{k}-{n}.bild').write_bytes(q.read())
    t = ordner.parent
    lauf = lambda *b: subprocess.run(b, check=True, cwd=t, stdout=subprocess.PIPE).stdout
    (t / 'pub.pem').write_bytes(base64.b64decode(os.environ['SCHLUESSEL']))
    (t / 'pw').write_text(secrets.token_hex(32))
    lauf('tar', 'czf', 'g.tgz', 'geheim')
    lauf('openssl', 'enc', '-aes-256-cbc', '-pbkdf2', '-in', 'g.tgz', '-out', 'g.enc', '-pass', 'file:pw')
    lauf('openssl', 'pkeyutl', '-encrypt', '-pubin', '-inkey', 'pub.pem', '-pkeyopt', 'rsa_padding_mode:oaep', '-in', 'pw', '-out', 'pw.enc')
    print('PW', base64.b64encode((t / 'pw.enc').read_bytes()).decode())
    d = base64.b64encode((t / 'g.enc').read_bytes()).decode()
    for i in range(0, len(d), 8000):
        print('GE', d[i:i + 8000])
    for n in ('pw', 'g.tgz'):
        (t / n).unlink()


def main():
    global MARKE
    MARKE = marke()
    app = [x for x in apple(f'apps?filter[bundleId]={APP}')['data'] if x['attributes']['bundleId'] == APP][0]['id']
    stand(app)
    if os.environ.get('SCHLUESSEL'):
        geheim(app)
    da = bekannte()
    for art in ('Crash', 'Screenshot'):
        r = apple(f'apps/{app}/betaFeedback{art}Submissions?include=build&sort=-createdDate&limit=50')
        builds = {x['id']: x['attributes']['version'] for x in r.get('included', []) if x['type'] == 'builds'}
        neu = [d for d in r['data'] if d['id'] not in da]
        print(f'{art}: {len(r["data"])} bei Apple, {len(neu)} neu')
        for d in reversed(neu):
            melde(app, art, d, builds)


if __name__ == '__main__':
    main()
