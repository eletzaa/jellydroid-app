"""Kleiner Dateiserver mit Teilabrufen, die AVPlayer für MP4 braucht: server.py <Ordner> <Port>"""
import http.server, os, re, sys

class H(http.server.SimpleHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    extensions_map = {".m3u8": "application/vnd.apple.mpegurl", ".ts": "video/mp2t", ".mp4": "video/mp4", ".m4s": "video/mp4", ".mkv": "video/x-matroska", "": "application/octet-stream"}

    def do_GET(self):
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
