"""Jellyfin und Seerr mit erfundenen Titeln, für Prüfungen im iPhone-Simulator und die Bilder im README.
Aufruf: demo.py <Port> [Film]. Die Bilder kommen aus assets/bilder. VERZUG=2 lässt ihn erst nach zwei Sekunden antworten."""
import http.server, json, os, pathlib, re, sys, time
from urllib.parse import parse_qs, urlsplit

wurzel = pathlib.Path(__file__).resolve().parent.parent
film = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else None
verzug = float(os.environ.get('VERZUG', 0))
ticks = lambda m: round(m * 6e8)


def titel(name, bild, jahr, genre, note, min=0, fsk=12, gesehen=0, text='', leute=()):
    return {'Id': bild, 'Type': 'Movie' if min else 'Series', 'Name': name, 'ProductionYear': jahr, 'Genres': [genre], 'CommunityRating': note, 'OfficialRating': f'DE-{fsk}', 'Overview': text, 'RunTimeTicks': ticks(min),
            'ChildCount': None if min else 2, 'BackdropImageTags': ['1'], 'People': [{'Type': 'Actor', 'Name': p, 'Id': p} for p in leute], 'RemoteTrailers': [{'Url': 'https://example.org'}],
            'UserData': {'PlaybackPositionTicks': ticks(min * gesehen)}}


TITEL = [
    titel('Der Leuchtturm', 'meer', 2023, 'Drama', 7.4, 118, gesehen=.65, text='Ein Winter allein auf der Insel: Der neue Wärter merkt bald, dass das Licht nicht nur Schiffe lenkt.', leute=['Hanno Albers', 'Greta Sommer']),
    titel('Gipfelsturm', 'berge', 2021, 'Abenteuer', 7.1, 97),
    titel('Mord am Kanal', 'stadt', 2025, 'Krimi', 7.6),
    titel('Neonstadt', 'neon', 2024, 'Science-Fiction', 8.0),
    titel('Nordlicht', 'polarlicht', 2024, 'Krimi', 8.1, text='Während über dem Fjord die Polarnacht beginnt, findet Ida im alten Funkhaus eine Nachricht, die zwanzig Jahre zu spät angekommen ist.', leute=['Ida Lund', 'Jonas Berg', 'Mara Holm', 'Erik Dahl']),
    titel('Sternenstaub', 'weltall', 2025, 'Science-Fiction', 7.9, 131),
    titel('Stille Wasser', 'see', 2025, 'Krimi', 7.2, 104),
    titel('Wüstenwind', 'wueste', 2022, 'Abenteuer', 6.9, 112),
]
VON = {t['Id']: t for t in TITEL}
FOLGEN = [
    {'Id': f'f{s}{i + 1}', 'Type': 'Episode', 'Name': n, 'SeriesName': 'Nordlicht', 'SeriesId': 'polarlicht', 'ParentIndexNumber': s, 'IndexNumber': i + 1, 'RunTimeTicks': ticks(52), 'ParentBackdropItemId': 'polarlicht', 'ImageTags': {'Primary': '1'},
     'UserData': {'Played': s == 1 or i < 4, 'PlaybackPositionTicks': ticks(22) if s == 2 and i == 4 else 0}}
    for s in (1, 2) for i, n in enumerate(['Funkstille', 'Das Eis', 'Zeichen', 'Unter dem Fjord', 'Die lange Nacht', 'Nordwind'])]
FOLGENBILD = ['neon', 'schnee', 'stadt', 'see', 'polarlicht', 'berge']
QUELLE = {'MediaSources': [{'Id': 'q', 'Container': 'mp4', 'Bitrate': 12000000, 'Size': 4700000000, 'SupportsDirectPlay': True, 'DefaultAudioStreamIndex': 1, 'MediaStreams': [
    {'Type': 'Video', 'Index': 0, 'Codec': 'hevc', 'Width': 3840, 'Height': 2160, 'VideoRangeType': 'DOVI'},
    {'Type': 'Audio', 'Index': 1, 'Codec': 'eac3', 'Language': 'ger', 'Channels': 6, 'Title': 'Dolby Atmos'},
    {'Type': 'Subtitle', 'Index': 2, 'Codec': 'subrip', 'Language': 'ger'}]}]}


def seerr(id, name, bild, jahr, genre, serie=False, status=1):
    r = {'id': id, 'mediaType': 'tv' if serie else 'movie', 'name' if serie else 'title': name, 'firstAirDate' if serie else 'releaseDate': f'{jahr}-10-01', 'backdropPath': f'/{bild}.jpg', 'voteAverage': 8.2, 'genres': [{'name': genre}],
         'overview': 'Eine Familie, ein Weingut und der Herbst, in dem alles verkauft werden soll.', 'mediaInfo': {'status': status}}
    if serie:
        r['seasons'] = [{'seasonNumber': 1, 'episodeCount': 8}, {'seasonNumber': 2, 'episodeCount': 6}]
    return r


SEERR = {x['id']: x for x in [seerr(1, 'Herbstlaub', 'herbst', 2024, 'Drama', serie=True), seerr(2, 'Waldgeister', 'wald', 2025, 'Fantasy'), seerr(3, 'Canyon Run', 'canyon', 2025, 'Action', status=2), seerr(4, 'Schneefall', 'schnee', 2025, 'Krimi', status=3)]}


def antwort(p, q):
    w = lambda k: (q.get(k) or [''])[0]
    liste = lambda l: {'Items': l, 'TotalRecordCount': len(l)}
    if p.startswith('/api/v1/'):
        p = p[8:]
        if p == 'request':
            return {'results': [{'status': 2, 'type': 'movie', 'media': {'mediaType': 'movie', 'tmdbId': n, 'status': SEERR[n]['mediaInfo']['status']}} for n in (3, 4)]}
        if m := re.fullmatch(r'(?:tv|movie)/(\d+)', p):
            return SEERR.get(int(m[1]))
        if p == 'auth/me':
            return {'id': 1}
        if p in ('search', 'discover/trending'):
            return {'results': [SEERR[1], SEERR[2]]}
        if p == 'discover/movies':
            return {'results': [SEERR[2], SEERR[3], SEERR[4]]}
        return {'results': [SEERR[1]] if p == 'discover/tv' else []}
    if '/PlaybackInfo' in p:
        return QUELLE
    if p.endswith('/Episodes'):
        return liste([{**f, **QUELLE} for f in FOLGEN])
    if p == '/UserItems/Resume':
        return liste([FOLGEN[10], VON['meer']])
    if p == '/Shows/NextUp':
        return liste([FOLGEN[10]] if w('SeriesId') else [])
    if p.endswith('/Similar'):
        return liste([VON['neon'], VON['see'], VON['stadt']])
    if p == '/Genres':
        return liste([{'Name': g, 'MovieCount': 2} for g in ('Krimi', 'Drama', 'Science-Fiction', 'Abenteuer')])
    if p == '/Users/Public':
        return [{'Id': 'lena', 'Name': 'Lena'}, {'Id': 'tom', 'Name': 'Tom'}]
    if p == '/Users/lena/Items':
        if w('Person') or 'BoxSet' in w('IncludeItemTypes') or w('IsFavorite'):
            return liste([])
        l = [x for x in TITEL if x['Type'] in w('IncludeItemTypes').split(',') and w('searchTerm').lower() in x['Name'].lower() and w('Genres') in ('', x['Genres'][0])]
        if w('SortBy') == 'DateCreated':
            l = [VON[b] for b in ('weltall', 'neon', 'see', 'stadt')]
        return liste(l)
    if m := re.fullmatch(r'/Users/lena/Items/(\w+)', p):
        t = next((f for f in FOLGEN if f['Id'] == m[1]), VON.get(m[1]))
        return t and {**t, **QUELLE}
    if p == '/System/Info/Public':
        return {'ServerName': 'Zuhause', 'Id': 'demo', 'ProductName': 'Jellyfin Server', 'Version': '10.11.0'}
    if p == '/QuickConnect/Initiate':
        return {'Code': '482913', 'Secret': 'geheim'}
    if p == '/QuickConnect/Connect':
        return {'Authenticated': False}


class H(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def gib(self, code, art, b, kopf={}):
        self.send_response(code)
        for k, v in {'Content-Type': art, 'Content-Length': str(len(b)), **kopf}.items():
            self.send_header(k, v)
        self.end_headers()
        try:
            if self.command != 'HEAD':
                self.wfile.write(b)
        except (BrokenPipeError, ConnectionResetError):
            pass

    def do_GET(self):
        n = int(self.headers.get('Content-Length') or 0)
        if n:
            self.rfile.read(n)
        u = urlsplit(self.path)
        if m := re.match(r'/Items/(\w+)/Images/', u.path):
            b = FOLGENBILD[int(m[1][2]) - 1] if re.fullmatch(r'f\d\d', m[1]) else m[1]
            f = wurzel / 'assets/bilder' / f'{b}.jpg'
            return self.gib(200, 'image/jpeg', f.read_bytes()) if f.exists() else self.gib(404, 'text/plain', b'')
        if u.path.endswith('.srt'):
            return self.gib(200, 'text/plain', '1\n00:00:01,000 --> 00:50:00,000\nHörst du das auch?\nDa ist jemand auf der Frequenz.\n'.encode())
        if u.path.startswith('/Videos/') and film:
            g = film.stat().st_size
            r = re.match(r'bytes=(\d+)-(\d*)', self.headers.get('Range', ''))
            a, e = (int(r[1]), min(int(r[2] or g - 1), g - 1)) if r else (0, g - 1)
            self.send_response(206 if r else 200)
            for k, v in {'Content-Type': 'video/mp4', 'Content-Length': str(e - a + 1), 'Accept-Ranges': 'bytes', **({'Content-Range': f'bytes {a}-{e}/{g}'} if r else {})}.items():
                self.send_header(k, v)
            self.end_headers()
            print(self.command, self.path.split('?')[0], a, e, flush=True)
            with film.open('rb') as f:
                f.seek(a)
                try:
                    while a <= e and self.command != 'HEAD' and (b := f.read(min(1 << 18, e - a + 1))):
                        self.wfile.write(b)
                        a += len(b)
                except (BrokenPipeError, ConnectionResetError):
                    self.close_connection = True
            return
        time.sleep(verzug)
        j = antwort(u.path, parse_qs(u.query)) if self.command == 'GET' or '/PlaybackInfo' in u.path or u.path == '/QuickConnect/Initiate' else {}
        self.gib(404 if j is None else 200, 'application/json', json.dumps(j).encode())

    do_POST = do_DELETE = do_HEAD = do_GET

    def log_message(self, *a):
        pass


http.server.ThreadingHTTPServer(('127.0.0.1', int(sys.argv[1])), H).serve_forever()
