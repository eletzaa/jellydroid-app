"""Jellyfin and Seerr with made-up titles, for checks in the iPhone simulator and the pictures in the README.
Usage: demo.py <port> [film]. The pictures come from assets/bilder. DELAY=2 makes it answer only after two seconds."""
import http.server, json, os, pathlib, re, sys, time
from urllib.parse import parse_qs, urlsplit

root = pathlib.Path(__file__).resolve().parent.parent
film = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else None
delay = float(os.environ.get('DELAY', 0))
ticks = lambda m: round(m * 6e8)


def title(name, image, year, genre, rating, min=0, fsk=12, watched=0, text='', people=()):
    return {'Id': image, 'Type': 'Movie' if min else 'Series', 'Name': name, 'ProductionYear': year, 'Genres': [genre], 'CommunityRating': rating, 'OfficialRating': f'DE-{fsk}', 'Overview': text, 'RunTimeTicks': ticks(min),
            'ChildCount': None if min else 2, 'BackdropImageTags': ['1'], 'People': [{'Type': 'Actor', 'Name': p, 'Id': p} for p in people], 'RemoteTrailers': [{'Url': 'https://example.org'}],
            'UserData': {'PlaybackPositionTicks': ticks(min * watched)}}


TITLES = [
    title('Der Leuchtturm', 'meer', 2023, 'Drama', 7.4, 118, watched=.65, text='Ein Winter allein auf der Insel: Der neue Wärter merkt bald, dass das Licht nicht nur Schiffe lenkt.', people=['Hanno Albers', 'Greta Sommer']),
    title('Gipfelsturm', 'berge', 2021, 'Abenteuer', 7.1, 97),
    title('Mord am Kanal', 'stadt', 2025, 'Krimi', 7.6),
    title('Neonstadt', 'neon', 2024, 'Science-Fiction', 8.0),
    title('Nordlicht', 'polarlicht', 2024, 'Krimi', 8.1, text='Während über dem Fjord die Polarnacht beginnt, findet Ida im alten Funkhaus eine Nachricht, die zwanzig Jahre zu spät angekommen ist.', people=['Ida Lund', 'Jonas Berg', 'Mara Holm', 'Erik Dahl']),
    title('Sternenstaub', 'weltall', 2025, 'Science-Fiction', 7.9, 131),
    title('Stille Wasser', 'see', 2025, 'Krimi', 7.2, 104),
    title('Wüstenwind', 'wueste', 2022, 'Abenteuer', 6.9, 112),
]
BY_ID = {t['Id']: t for t in TITLES}
EPISODES = [
    {'Id': f'f{s}{i + 1}', 'Type': 'Episode', 'Name': n, 'SeriesName': 'Nordlicht', 'SeriesId': 'polarlicht', 'ParentIndexNumber': s, 'IndexNumber': i + 1, 'RunTimeTicks': ticks(52), 'ParentBackdropItemId': 'polarlicht', 'ImageTags': {'Primary': '1'},
     'UserData': {'Played': s == 1 or i < 4, 'PlaybackPositionTicks': ticks(22) if s == 2 and i == 4 else 0}}
    for s in (1, 2) for i, n in enumerate(['Funkstille', 'Das Eis', 'Zeichen', 'Unter dem Fjord', 'Die lange Nacht', 'Nordwind'])]
EPISODE_IMAGES = ['neon', 'schnee', 'stadt', 'see', 'polarlicht', 'berge']
SOURCE = {'MediaSources': [{'Id': 'q', 'Container': 'mp4', 'Bitrate': 12000000, 'Size': 4700000000, 'SupportsDirectPlay': True, 'DefaultAudioStreamIndex': 1, 'MediaStreams': [
    {'Type': 'Video', 'Index': 0, 'Codec': 'hevc', 'Width': 3840, 'Height': 2160, 'VideoRangeType': 'DOVI'},
    {'Type': 'Audio', 'Index': 1, 'Codec': 'eac3', 'Language': 'ger', 'Channels': 6, 'Title': 'Dolby Atmos'},
    {'Type': 'Subtitle', 'Index': 2, 'Codec': 'subrip', 'Language': 'ger'}]}]}


def seerr(id, name, image, year, genre, series=False, status=1):
    r = {'id': id, 'mediaType': 'tv' if series else 'movie', 'name' if series else 'title': name, 'firstAirDate' if series else 'releaseDate': f'{year}-10-01', 'backdropPath': f'/{image}.jpg', 'voteAverage': 8.2, 'genres': [{'name': genre}],
         'overview': 'Eine Familie, ein Weingut und der Herbst, in dem alles verkauft werden soll.', 'mediaInfo': {'status': status}}
    if series:
        r['seasons'] = [{'seasonNumber': 1, 'episodeCount': 8}, {'seasonNumber': 2, 'episodeCount': 6}]
    return r


SEERR = {x['id']: x for x in [seerr(1, 'Herbstlaub', 'herbst', 2024, 'Drama', series=True), seerr(2, 'Waldgeister', 'wald', 2025, 'Fantasy'), seerr(3, 'Canyon Run', 'canyon', 2025, 'Action', status=2), seerr(4, 'Schneefall', 'schnee', 2025, 'Krimi', status=3)]}


def answer(p, q):
    w = lambda k: (q.get(k) or [''])[0]
    items = lambda l: {'Items': l, 'TotalRecordCount': len(l)}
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
        return SOURCE
    if p.endswith('/Episodes'):
        return items([{**f, **SOURCE} for f in EPISODES])
    if p == '/UserItems/Resume':
        return items([EPISODES[10], BY_ID['meer']])
    if p == '/Shows/NextUp':
        return items([EPISODES[10]] if w('SeriesId') else [])
    if p.endswith('/Similar'):
        return items([BY_ID['neon'], BY_ID['see'], BY_ID['stadt']])
    if p == '/Genres':
        return items([{'Name': g, 'MovieCount': 2} for g in ('Krimi', 'Drama', 'Science-Fiction', 'Abenteuer')])
    if p == '/Users/Public':
        return [{'Id': 'lena', 'Name': 'Lena'}, {'Id': 'tom', 'Name': 'Tom'}]
    if p == '/Users/lena/Items':
        if w('Person') or 'BoxSet' in w('IncludeItemTypes') or w('IsFavorite'):
            return items([])
        l = [x for x in TITLES if x['Type'] in w('IncludeItemTypes').split(',') and w('searchTerm').lower() in x['Name'].lower() and w('Genres') in ('', x['Genres'][0])]
        if w('SortBy') == 'DateCreated':
            l = [BY_ID[b] for b in ('weltall', 'neon', 'see', 'stadt')]
        return items(l)
    if m := re.fullmatch(r'/Users/lena/Items/(\w+)', p):
        t = next((f for f in EPISODES if f['Id'] == m[1]), BY_ID.get(m[1]))
        return t and {**t, **SOURCE}
    if p == '/System/Info/Public':
        return {'ServerName': 'Zuhause', 'Id': 'demo', 'ProductName': 'Jellyfin Server', 'Version': '10.11.0'}
    if p == '/QuickConnect/Initiate':
        return {'Code': '482913', 'Secret': 'secret'}
    if p == '/QuickConnect/Connect':
        return {'Authenticated': False}


class H(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def reply(self, code, kind, b, headers={}):
        self.send_response(code)
        for k, v in {'Content-Type': kind, 'Content-Length': str(len(b)), **headers}.items():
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
            b = EPISODE_IMAGES[int(m[1][2]) - 1] if re.fullmatch(r'f\d\d', m[1]) else m[1]
            f = root / 'assets/bilder' / f'{b}.jpg'
            return self.reply(200, 'image/jpeg', f.read_bytes()) if f.exists() else self.reply(404, 'text/plain', b'')
        if u.path.endswith('.srt'):
            return self.reply(200, 'text/plain', '1\n00:00:01,000 --> 00:50:00,000\nHörst du das auch?\nDa ist jemand auf der Frequenz.\n'.encode())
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
        time.sleep(delay)
        j = answer(u.path, parse_qs(u.query)) if self.command == 'GET' or '/PlaybackInfo' in u.path or u.path == '/QuickConnect/Initiate' else {}
        self.reply(404 if j is None else 200, 'application/json', json.dumps(j).encode())

    do_POST = do_DELETE = do_HEAD = do_GET

    def log_message(self, *a):
        pass


http.server.ThreadingHTTPServer(('127.0.0.1', int(sys.argv[1])), H).serve_forever()
