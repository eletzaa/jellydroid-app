"""Small file server with range requests, which AVPlayer needs for MP4: server.py <folder> <port>"""
import http.server, json, os, re, sys

# A title as from Jellyfin, for the download test
TITLE = {"MediaSources": [{"Id": "source", "Container": "mkv", "Bitrate": 1000000, "RunTimeTicks": 200000000, "MediaStreams": [
    {"Type": "Video", "Index": 0, "Codec": "hevc", "Width": 640, "Height": 360},
    {"Type": "Audio", "Index": 1, "Codec": "aac", "Language": "ger", "Channels": 1},
    {"Type": "Subtitle", "Index": 2, "Codec": "subrip", "Language": "ger", "IsTextSubtitleStream": True}]}]}

class H(http.server.SimpleHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    extensions_map = {".m3u8": "application/vnd.apple.mpegurl", ".ts": "video/mp2t", ".mp4": "video/mp4", ".m4s": "video/mp4", ".mkv": "video/x-matroska", "": "application/octet-stream"}

    def chunk(self, b):
        self.wfile.write(b"%x\r\n%s\r\n" % (len(b), b))

    def jellyfin(self, path):
        if path.endswith(".srt"):
            kind, b = "text/plain", b"1\n00:00:01,000 --> 00:00:04,000\nHallo\n"
        elif path.endswith("/stream.mp4"):
            # Converted: without a length and without range requests
            self.send_response(200)
            self.send_header("Content-Type", "video/mp4")
            self.send_header("Transfer-Encoding", "chunked")
            self.end_headers()
            with open("fragment.mp4", "rb") as f:
                while b := f.read(65536):
                    self.chunk(b)
            return self.chunk(b"")
        else:
            kind, b = "application/json", json.dumps(TITLE).encode()
        self.send_response(200)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def do_GET(self):
        if self.path.startswith("/jf/"):
            return self.jellyfin(self.path.split("?")[0])
        p, m = self.translate_path(self.path), re.match(r"bytes=(\d+)-(\d*)", self.headers.get("Range", ""))
        if not m or not os.path.isfile(p):
            return super().do_GET()
        n = os.path.getsize(p)
        a, b = int(m[1]), min(int(m[2] or n - 1), n - 1)
        self.send_response(206)
        self.send_header("Content-Type", self.guess_type(p))
        self.send_header("Accept-Ranges", "bytes")
        self.send_header("Content-Range", f"bytes {a}-{b}/{n}")
        self.send_header("Content-Length", str(b - a + 1))
        self.end_headers()
        with open(p, "rb") as f:
            f.seek(a)
            try:
                self.wfile.write(f.read(b - a + 1))
            except (BrokenPipeError, ConnectionResetError):
                pass

    def log_message(self, *a):
        pass

os.chdir(sys.argv[1])
http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[2])), H).serve_forever()
