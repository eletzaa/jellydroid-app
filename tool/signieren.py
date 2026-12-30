#!/usr/bin/env python3
"""Signiert das exportierte Paket mit einem eigenen Zertifikat, das nur für diesen Lauf gilt.

Xcode schreibt Umlaute im Teamnamen anders in die Signatur als Apple ins Zertifikat und Apple lehnt das Paket
dann mit 90035 ab (developer.apple.com/forums/thread/843700). codesign mit fester Team-ID umgeht das.

signieren.py <ipa> <neue ipa>   legt Zertifikat und Profil an und signiert
signieren.py aufraeumen         widerruft genau dieses Zertifikat und löscht das Profil
"""
import base64, glob, json, os, plistlib, secrets, subprocess, sys, time, urllib.error, urllib.request

TMP = os.environ['RUNNER_TEMP']
ORT, STAND, BUND = f'{TMP}/signatur', f'{TMP}/signatur/stand.json', f'{TMP}/signatur/lauf.keychain-db'
TEAM, APP = os.environ['APPLE_TEAM_ID'], 'de.jellydroid.app'
OPENSSL = '/usr/bin/openssl'


def lauf(*a, **k):
    return subprocess.run(a, check=True, stdout=subprocess.PIPE, **k).stdout


def b64(b):
    return base64.urlsafe_b64encode(b).rstrip(b'=').decode()


def marke():
    kopf = {'alg': 'ES256', 'kid': os.environ['ASC_KEY_ID'], 'typ': 'JWT'}
    jetzt = int(time.time())
    inhalt = {'iss': os.environ['ASC_ISSUER_ID'], 'iat': jetzt - 30, 'exp': jetzt + 600, 'aud': 'appstoreconnect-v1'}
    text = f'{b64(json.dumps(kopf).encode())}.{b64(json.dumps(inhalt).encode())}'
    der = lauf(OPENSSL, 'dgst', '-sha256', '-sign', f'{TMP}/key.p8', input=text.encode())
    # DER mit zwei Zahlen in 2 x 32 Byte
    n = 4 + der[3]
    r, s = der[4:n], der[n + 2:n + 2 + der[n + 1]]
    return f'{text}.{b64(b"".join(z.lstrip(bytes(1)).rjust(32, bytes(1)) for z in (r, s)))}'


def api(art, weg, daten=None):
    r = urllib.request.Request(f'https://api.appstoreconnect.apple.com/v1/{weg}', method=art, data=daten and json.dumps({'data': daten}).encode(),
                               headers={'Authorization': f'Bearer {marke()}', 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(r, timeout=60) as a:
            t = a.read()
            return json.loads(t)['data'] if t else None
    except urllib.error.HTTPError as e:
        sys.exit(f'::error::{art} {weg.split("?")[0]}: {e.code} {e.read().decode()[:600]}')


def merke(**neu):
    alt = json.load(open(STAND)) if os.path.exists(STAND) else {}
    json.dump({**alt, **neu}, open(STAND, 'w'))


def signieren(ipa, neu):
    os.makedirs(ORT, mode=0o700)
    os.chdir(ORT)
    lauf(OPENSSL, 'req', '-new', '-newkey', 'rsa:2048', '-nodes', '-keyout', 'key.pem', '-out', 'csr.pem', '-subj', '/CN=Jellydroid')
    z = api('POST', 'certificates', {'type': 'certificates', 'attributes': {'certificateType': 'DISTRIBUTION', 'csrContent': open('csr.pem').read()}})
    merke(zertifikat=z['id'])
    kennung = [b for b in api('GET', f'bundleIds?filter[identifier]={APP}&limit=200') if b['attributes']['identifier'] == APP][0]['id']
    p = api('POST', 'profiles', {'type': 'profiles', 'attributes': {'name': f'Jellydroid {int(time.time())}', 'profileType': 'IOS_APP_STORE'}, 'relationships': {
        'bundleId': {'data': {'type': 'bundleIds', 'id': kennung}}, 'certificates': {'data': [{'type': 'certificates', 'id': z['id']}]}}})
    merke(profil=p['id'])

    open('cert.cer', 'wb').write(base64.b64decode(z['attributes']['certificateContent']))
    lauf(OPENSSL, 'x509', '-inform', 'DER', '-in', 'cert.cer', '-out', 'cert.pem')
    wort = secrets.token_hex(16)
    lauf(OPENSSL, 'pkcs12', '-export', '-inkey', 'key.pem', '-in', 'cert.pem', '-out', 'cert.p12', '-passout', f'pass:{wort}')
    lauf('security', 'create-keychain', '-p', wort, BUND)
    lauf('security', 'set-keychain-settings', '-t', '3600', BUND)
    lauf('security', 'unlock-keychain', '-p', wort, BUND)
    lauf('security', 'import', 'cert.p12', '-k', BUND, '-P', wort, '-T', '/usr/bin/codesign')
    lauf('security', 'set-key-partition-list', '-S', 'apple-tool:,apple:', '-s', '-k', wort, BUND, stderr=subprocess.DEVNULL)
    bisher = [x.strip().strip('"') for x in lauf('security', 'list-keychains', '-d', 'user').decode().splitlines()]
    lauf('security', 'list-keychains', '-d', 'user', '-s', BUND, *bisher)
    wer = lauf(OPENSSL, 'x509', '-in', 'cert.pem', '-noout', '-fingerprint', '-sha1').decode().strip().split('=')[1].replace(':', '')

    lauf('unzip', '-q', ipa, '-d', 'paket')
    app = glob.glob('paket/Payload/*.app')[0]
    open('rechte.plist', 'wb').write(lauf('codesign', '-d', '--entitlements', '-', '--xml', app, stderr=subprocess.DEVNULL))
    open(f'{app}/embedded.mobileprovision', 'wb').write(base64.b64decode(p['attributes']['profileContent']))

    def zeichne(pfad, *mehr):
        info = f'{pfad}/Info.plist'
        name = plistlib.load(open(info, 'rb'))['CFBundleIdentifier'] if os.path.exists(info) else os.path.basename(pfad).rsplit('.', 1)[0]
        regel = f'=designated => anchor apple generic and identifier "{name}" and certificate leaf[subject.OU] = "{TEAM}"'
        lauf('codesign', '--force', '--sign', wer, '--keychain', BUND, '--timestamp=none', '--identifier', name, '--requirements', regel, *mehr, pfad)

    for f in sorted(glob.glob(f'{app}/Frameworks/*')):
        zeichne(f)
    zeichne(app, '--entitlements', 'rechte.plist', '--generate-entitlement-der')
    lauf('codesign', '--verify', '--deep', '--strict', '--verbose=2', app)
    for f in glob.glob(f'{app}/Frameworks/*'):
        lauf('codesign', '--verify', '--strict', '--verbose=2', f)
    subprocess.run(['zip', '-qry', neu, '.'], check=True, cwd='paket')
    print('Signiert:', neu)


def aufraeumen():
    if os.path.exists(STAND):
        s = json.load(open(STAND))
        if 'profil' in s:
            api('DELETE', f'profiles/{s["profil"]}')
        if 'zertifikat' in s:
            api('DELETE', f'certificates/{s["zertifikat"]}')
        print('Zertifikat und Profil entfernt')
    if os.path.exists(BUND):
        subprocess.run(['security', 'delete-keychain', BUND])
    subprocess.run(['rm', '-rf', ORT])


if __name__ == '__main__':
    aufraeumen() if sys.argv[1] == 'aufraeumen' else signieren(os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]))
