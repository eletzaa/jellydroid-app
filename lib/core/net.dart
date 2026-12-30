import 'dart:async';
import 'dart:convert';
import 'dart:io';

class HttpError implements Exception {
  HttpError(this.code, this.body);
  final int code;
  final String body;
  @override
  String toString() => 'HTTP $code';
}

class Reply {
  Reply(this.code, this.body, this.cookies);
  final int code;
  final String body;
  final List<String> cookies;
  dynamic get json => body.isEmpty ? null : jsonDecode(body);
}

final _http = HttpClient()
  ..connectionTimeout = const Duration(seconds: 8)
  ..idleTimeout = const Duration(seconds: 20)
  ..userAgent = 'Jellydroid';

Future<Reply> send(String method, String url, {Map<String, String> headers = const {}, Object? body, Duration timeout = const Duration(seconds: 20)}) async {
  Future<Reply> run() async {
    final req = await _http.openUrl(method, Uri.parse(url));
    headers.forEach(req.headers.set);
    req.headers.set('Accept', 'application/json');
    if (body != null) {
      final b = utf8.encode(jsonEncode(body));
      req.headers.contentType = ContentType.json;
      req.contentLength = b.length;
      req.add(b);
    } else if (method != 'GET') {
      req.contentLength = 0;
    }
    final res = await req.close();
    final text = await res.transform(const Utf8Decoder(allowMalformed: true)).join();
    final r = Reply(res.statusCode, text, res.headers['set-cookie'] ?? const []);
    if (r.code < 200 || r.code > 299) throw HttpError(r.code, text);
    return r;
  }

  return run().timeout(timeout);
}

/// Ergänzt https://, entfernt Schrägstriche am Ende. Im Heimnetz (IP, .local, Port 8096) gilt http://.
String cleanUrl(String s) {
  var u = s.trim();
  while (u.endsWith('/')) {
    u = u.substring(0, u.length - 1);
  }
  if (u.isEmpty || u.contains('://')) return u;
  final host = u.split('/').first.split(':').first;
  final local = RegExp(r'^(\d+\.){3}\d+$').hasMatch(host) || host.endsWith('.local') || host == 'localhost' || !host.contains('.');
  return '${local ? 'http' : 'https'}://$u';
}

String enc(String s) => Uri.encodeComponent(s);
