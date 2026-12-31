#!/usr/bin/env python3
"""Signs the exported package with a certificate of its own that is valid only for this run.

Xcode writes umlauts in the team name into the signature differently than Apple does into the certificate, and Apple then
rejects the package with 90035 (developer.apple.com/forums/thread/843700). codesign with a fixed team id avoids that.

sign.py <ipa> <new ipa>   creates certificate and profile and signs
sign.py cleanup           revokes exactly this certificate and deletes the profile
"""
import base64, glob, json, os, plistlib, secrets, subprocess, sys, time, urllib.error, urllib.request

TMP = os.environ['RUNNER_TEMP']
FOLDER, STATE, KEYCHAIN = f'{TMP}/signing', f'{TMP}/signing/state.json', f'{TMP}/signing/run.keychain-db'
TEAM, APP = os.environ['APPLE_TEAM_ID'], 'de.jellydroid.app'
OPENSSL = '/usr/bin/openssl'


def run(*a, **k):
    return subprocess.run(a, check=True, stdout=subprocess.PIPE, **k).stdout


def b64(b):
    return base64.urlsafe_b64encode(b).rstrip(b'=').decode()


def make_token():
    header = {'alg': 'ES256', 'kid': os.environ['ASC_KEY_ID'], 'typ': 'JWT'}
    now = int(time.time())
    claims = {'iss': os.environ['ASC_ISSUER_ID'], 'iat': now - 30, 'exp': now + 600, 'aud': 'appstoreconnect-v1'}
    text = f'{b64(json.dumps(header).encode())}.{b64(json.dumps(claims).encode())}'
    der = run(OPENSSL, 'dgst', '-sha256', '-sign', f'{TMP}/key.p8', input=text.encode())
    # DER with two numbers to 2 x 32 bytes
    n = 4 + der[3]
    r, s = der[4:n], der[n + 2:n + 2 + der[n + 1]]
    return f'{text}.{b64(b"".join(z.lstrip(bytes(1)).rjust(32, bytes(1)) for z in (r, s)))}'


def api(method, path, data=None):
    r = urllib.request.Request(f'https://api.appstoreconnect.apple.com/v1/{path}', method=method, data=data and json.dumps({'data': data}).encode(),
                               headers={'Authorization': f'Bearer {make_token()}', 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(r, timeout=60) as a:
            t = a.read()
            return json.loads(t)['data'] if t else None
    except urllib.error.HTTPError as e:
        sys.exit(f'::error::{method} {path.split("?")[0]}: {e.code} {e.read().decode()[:600]}')


def remember(**new):
    old = json.load(open(STATE)) if os.path.exists(STATE) else {}
    json.dump({**old, **new}, open(STATE, 'w'))


def sign(ipa, new):
    os.makedirs(FOLDER, mode=0o700)
    os.chdir(FOLDER)
    run(OPENSSL, 'req', '-new', '-newkey', 'rsa:2048', '-nodes', '-keyout', 'key.pem', '-out', 'csr.pem', '-subj', '/CN=Jellydroid')
    z = api('POST', 'certificates', {'type': 'certificates', 'attributes': {'certificateType': 'DISTRIBUTION', 'csrContent': open('csr.pem').read()}})
    remember(certificate=z['id'])
    bundle = [b for b in api('GET', f'bundleIds?filter[identifier]={APP}&limit=200') if b['attributes']['identifier'] == APP][0]['id']
    p = api('POST', 'profiles', {'type': 'profiles', 'attributes': {'name': f'Jellydroid {int(time.time())}', 'profileType': 'IOS_APP_STORE'}, 'relationships': {
        'bundleId': {'data': {'type': 'bundleIds', 'id': bundle}}, 'certificates': {'data': [{'type': 'certificates', 'id': z['id']}]}}})
    remember(profile=p['id'])

    open('cert.cer', 'wb').write(base64.b64decode(z['attributes']['certificateContent']))
    run(OPENSSL, 'x509', '-inform', 'DER', '-in', 'cert.cer', '-out', 'cert.pem')
    password = secrets.token_hex(16)
    run(OPENSSL, 'pkcs12', '-export', '-inkey', 'key.pem', '-in', 'cert.pem', '-out', 'cert.p12', '-passout', f'pass:{password}')
    run('security', 'create-keychain', '-p', password, KEYCHAIN)
    run('security', 'set-keychain-settings', '-t', '3600', KEYCHAIN)
    run('security', 'unlock-keychain', '-p', password, KEYCHAIN)
    run('security', 'import', 'cert.p12', '-k', KEYCHAIN, '-P', password, '-T', '/usr/bin/codesign')
    run('security', 'set-key-partition-list', '-S', 'apple-tool:,apple:', '-s', '-k', password, KEYCHAIN, stderr=subprocess.DEVNULL)
    existing = [x.strip().strip('"') for x in run('security', 'list-keychains', '-d', 'user').decode().splitlines()]
    run('security', 'list-keychains', '-d', 'user', '-s', KEYCHAIN, *existing)
    identity = run(OPENSSL, 'x509', '-in', 'cert.pem', '-noout', '-fingerprint', '-sha1').decode().strip().split('=')[1].replace(':', '')

    run('unzip', '-q', ipa, '-d', 'package')
    app = glob.glob('package/Payload/*.app')[0]
    open('entitlements.plist', 'wb').write(run('codesign', '-d', '--entitlements', '-', '--xml', app, stderr=subprocess.DEVNULL))
    open(f'{app}/embedded.mobileprovision', 'wb').write(base64.b64decode(p['attributes']['profileContent']))

    def sign_code(path, *more):
        info = f'{path}/Info.plist'
        name = plistlib.load(open(info, 'rb'))['CFBundleIdentifier'] if os.path.exists(info) else os.path.basename(path).rsplit('.', 1)[0]
        requirement = f'=designated => anchor apple generic and identifier "{name}" and certificate leaf[subject.OU] = "{TEAM}"'
        run('codesign', '--force', '--sign', identity, '--keychain', KEYCHAIN, '--timestamp=none', '--identifier', name, '--requirements', requirement, *more, path)

    for f in sorted(glob.glob(f'{app}/Frameworks/*')):
        sign_code(f)
    sign_code(app, '--entitlements', 'entitlements.plist', '--generate-entitlement-der')
    run('codesign', '--verify', '--deep', '--strict', '--verbose=2', app)
    for f in glob.glob(f'{app}/Frameworks/*'):
        run('codesign', '--verify', '--strict', '--verbose=2', f)
    subprocess.run(['zip', '-qry', new, '.'], check=True, cwd='package')
    print('Signed:', new)


def cleanup():
    if os.path.exists(STATE):
        s = json.load(open(STATE))
        if 'profile' in s:
            api('DELETE', f'profiles/{s["profile"]}')
        if 'certificate' in s:
            api('DELETE', f'certificates/{s["certificate"]}')
        print('Certificate and profile removed')
    if os.path.exists(KEYCHAIN):
        subprocess.run(['security', 'delete-keychain', KEYCHAIN])
    subprocess.run(['rm', '-rf', FOLDER])


if __name__ == '__main__':
    cleanup() if sys.argv[1] == 'cleanup' else sign(os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]))
