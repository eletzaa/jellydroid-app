#!/usr/bin/env python3
"""Fetches crashes and feedback from TestFlight and opens an issue for each new one.

The repository is public: name, e-mail, text and pictures of the testers stay with Apple. The id in the issue tells which report is already there.
"""
import base64, json, os, pathlib, re, secrets, subprocess, sys, time, urllib.error, urllib.request

APP, REPO = 'de.jellydroid.app', os.environ['GITHUB_REPOSITORY']


def b64(b):
    return base64.urlsafe_b64encode(b).rstrip(b'=').decode()


def make_token():
    now = int(time.time())
    parts = [{'alg': 'ES256', 'kid': os.environ['ASC_KEY_ID'], 'typ': 'JWT'},
             {'iss': os.environ['ASC_ISSUER_ID'], 'iat': now - 30, 'exp': now + 900, 'aud': 'appstoreconnect-v1'}]
    text = '.'.join(b64(json.dumps(t).encode()) for t in parts)
    der = subprocess.run(['openssl', 'dgst', '-sha256', '-sign', f'{os.environ["RUNNER_TEMP"]}/key.p8'], input=text.encode(), check=True, stdout=subprocess.PIPE).stdout
    # DER with two numbers to 2 x 32 bytes
    n = 4 + der[3]
    numbers = der[4:n], der[n + 2:n + 2 + der[n + 1]]
    return f'{text}.{b64(b"".join(z.lstrip(bytes(1)).rjust(32, bytes(1)) for z in numbers))}'


def fetch(url, headers, method='GET', data=None, empty=()):
    r = urllib.request.Request(url, method=method, data=None if data is None else json.dumps(data).encode(), headers=headers)
    try:
        with urllib.request.urlopen(r, timeout=60) as a:
            return json.loads(a.read() or b'null')
    except urllib.error.HTTPError as e:
        if e.code in empty:
            return None
        sys.exit(f'::error::{method} {url.split("?")[0]}: {e.code} {e.read().decode()[:400]}')


def apple(path, empty=()):
    return fetch(f'https://api.appstoreconnect.apple.com/v1/{path}', {'Authorization': f'Bearer {TOKEN}'}, empty=empty)


def github(path, method='GET', data=None, empty=()):
    headers = {'Authorization': f'Bearer {os.environ["GH_TOKEN"]}', 'Accept': 'application/vnd.github+json', 'Content-Type': 'application/json'}
    return fetch(f'https://api.github.com/repos/{REPO}/{path}', headers, method, data, empty)


def known_ids():
    ids, page = set(), 1
    while True:
        part = github(f'issues?state=all&labels=testflight&per_page=100&page={page}')
        for i in part:
            ids.update(re.findall(r'<!-- testflight:(\S+) -->', i['body'] or ''))
        if len(part) < 100:
            return ids
        page += 1


def shorten(log):
    """Head of the report and the crashed thread."""
    head = re.findall(r'^(?:Exception|Termination|Triggered|Application Specific|Last Exception).*$', log, re.M)
    thread = re.search(r'^Thread \d+(?: name:.*)?(?:\nThread \d+)? Crashed:.*?(?=\n\s*\n|\Z)', log, re.M | re.S)
    return '\n'.join(head + ['', *(thread[0].splitlines()[:40] if thread else [])]).strip()


def report(app, kind, d, builds):
    a, key = d['attributes'], d['id']
    build = builds.get(((d['relationships'].get('build') or {}).get('data') or {}).get('id'), '?')
    crash = kind == 'Crash'
    lines = [f'**Build:** {build}', f'**Gerät:** {a.get("deviceModel")}, iOS {a.get("osVersion")}', f'**Zeit:** {a.get("createdDate")}']
    if a.get('appUptimeInMilliseconds') is not None:
        lines.append(f'**Laufzeit der App:** {a["appUptimeInMilliseconds"] / 1000:.0f} s')
    parts = ['  \n'.join(lines)]
    if crash:
        log = ((apple(f'betaFeedbackCrashSubmissions/{key}/crashLog', empty=(404,)) or {}).get('data') or {}).get('attributes', {}).get('logText')
        if log:
            parts.append(f'```\n{shorten(log)[:20000].replace("```", "")}\n```')
        else:
            parts.append('Apple liefert zu diesem Absturz keinen Bericht.')
    if (a.get('comment') or '').strip() or a.get('screenshots'):
        parts.append(f'Text und Bilder stehen nur in [App Store Connect](https://appstoreconnect.apple.com/apps/{app}/testflight/{"crashes" if crash else "screenshots"}).')
    parts.append(f'<!-- testflight:{key} -->')
    title = f'{a.get("deviceModel")}, iOS {a.get("osVersion")}'
    i = github('issues', 'POST', {'title': f'{"Absturz" if crash else "Feedback"} (Build {build}): {title}', 'body': '\n\n'.join(parts), 'labels': ['testflight', 'absturz'] if crash else ['testflight']})
    print(f'Issue {i["number"]}: {kind} {key}')


def print_status(app):
    """Writes the state of the latest builds at Apple to the log."""
    d = apple(f'builds?filter[app]={app}&sort=-uploadedDate&limit=3&include=buildBetaDetail&fields[builds]=version,processingState,uploadedDate,buildBetaDetail')
    beta = {x['id']: x['attributes']['internalBuildState'] for x in d.get('included', [])}
    for b in d['data']:
        a, r = b['attributes'], (b['relationships'].get('buildBetaDetail') or {}).get('data')
        print(f"STATUS build {a['version']}: {a['processingState']}, internal {beta.get(r['id']) if r else '-'}, {a['uploadedDate']}")


def print_encrypted(app):
    """Writes texts, pictures and crash reports to the log, encrypted. Only whoever started the run can read them."""
    folder = pathlib.Path(os.environ['RUNNER_TEMP']) / 'secret'
    folder.mkdir()
    for kind in ('Crash', 'Screenshot'):
        r = apple(f'apps/{app}/betaFeedback{kind}Submissions?include=build&sort=-createdDate&limit=20')
        builds = {x['id']: x['attributes']['version'] for x in r.get('included', []) if x['type'] == 'builds'}
        for d in r['data']:
            a, k = d['attributes'], d['id']
            text = [f'{kind} {k}', f"Build {builds.get(((d['relationships'].get('build') or {}).get('data') or {}).get('id'), '?')}", str(a.get('createdDate')), str(a.get('deviceModel')), a.get('comment') or '']
            if kind == 'Crash':
                log = ((apple(f'betaFeedbackCrashSubmissions/{k}/crashLog', empty=(404,)) or {}).get('data') or {}).get('attributes', {}).get('logText')
                text.append(log or 'No report')
            (folder / f'{k}.txt').write_text('\n'.join(text))
            for n, b in enumerate(a.get('screenshots') or [], 1):
                with urllib.request.urlopen(b['url'], timeout=60) as q:
                    (folder / f'{k}-{n}.img').write_bytes(q.read())
    t = folder.parent
    run = lambda *b: subprocess.run(b, check=True, cwd=t, stdout=subprocess.PIPE).stdout
    (t / 'pub.pem').write_bytes(base64.b64decode(os.environ['PUBLIC_KEY']))
    (t / 'pw').write_text(secrets.token_hex(32))
    run('tar', 'czf', 'g.tgz', 'secret')
    run('openssl', 'enc', '-aes-256-cbc', '-pbkdf2', '-in', 'g.tgz', '-out', 'g.enc', '-pass', 'file:pw')
    run('openssl', 'pkeyutl', '-encrypt', '-pubin', '-inkey', 'pub.pem', '-pkeyopt', 'rsa_padding_mode:oaep', '-in', 'pw', '-out', 'pw.enc')
    print('PW', base64.b64encode((t / 'pw.enc').read_bytes()).decode())
    d = base64.b64encode((t / 'g.enc').read_bytes()).decode()
    for i in range(0, len(d), 8000):
        print('GE', d[i:i + 8000])
    for n in ('pw', 'g.tgz'):
        (t / n).unlink()


def main():
    global TOKEN
    TOKEN = make_token()
    app = [x for x in apple(f'apps?filter[bundleId]={APP}')['data'] if x['attributes']['bundleId'] == APP][0]['id']
    print_status(app)
    if os.environ.get('PUBLIC_KEY'):
        print_encrypted(app)
    known = known_ids()
    for kind in ('Crash', 'Screenshot'):
        r = apple(f'apps/{app}/betaFeedback{kind}Submissions?include=build&sort=-createdDate&limit=50')
        builds = {x['id']: x['attributes']['version'] for x in r.get('included', []) if x['type'] == 'builds'}
        new = [d for d in r['data'] if d['id'] not in known]
        print(f'{kind}: {len(r["data"])} at Apple, {len(new)} new')
        for d in reversed(new):
            report(app, kind, d, builds)


if __name__ == '__main__':
    main()
