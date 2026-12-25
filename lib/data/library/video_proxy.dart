import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

/// Plays server videos through Phlox itself: the video player is given an
/// address on this phone (127.0.0.1, with a random path), and Phlox fetches
/// the video from the server with its own checked connections. The login
/// never reaches the player, and a redirect from the server isn't followed
/// (the player would follow it, even from https to plain http, login and
/// all).
class VideoProxy {
  VideoProxy(this.client);

  /// From NetGuard.client: every connection checked where it's made.
  final http.Client client;

  HttpServer? _server;
  Future<HttpServer>? _starting;
  final _random = Random.secure();
  late final String _secret = _token(24);

  /// Videos handed out, newest last: what each local address fetches.
  final _videos = <String, (Uri, Map<String, String>)>{};

  String _token(int bytes) => [for (var i = 0; i < bytes; i++) _random.nextInt(256).toRadixString(16).padLeft(2, '0')].join();

  /// A local address that plays [upstream] (with [headers], the login).
  Future<Uri> serve(Uri upstream, Map<String, String> headers) async {
    final server = await (_starting ??= _start());
    final key = _token(16);
    _videos[key] = (upstream, headers);
    // Only the last few are kept: one plays at a time.
    while (_videos.length > 8) {
      _videos.remove(_videos.keys.first);
    }
    return Uri(scheme: 'http', host: '127.0.0.1', port: server.port, path: '/$_secret/$key');
  }

  Future<HttpServer> _start() async {
    final HttpServer server;
    try {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    } on Object {
      // Tried again with the next video, instead of failing every one.
      _starting = null;
      rethrow;
    }
    _server = server;
    server.listen(_handle, onError: (Object _) {});
    return server;
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    final parts = req.uri.pathSegments;
    final video = parts.length == 2 && parts[0] == _secret ? _videos[parts[1]] : null;
    if (video == null || (req.method != 'GET' && req.method != 'HEAD')) {
      res.statusCode = HttpStatus.notFound;
      await res.close();
      return;
    }
    final (upstream, headers) = video;
    final ask = http.Request(req.method, upstream)
      ..followRedirects = false
      ..headers.addAll(headers);
    // Not compressed: the sizes and ranges must be the file's own.
    ask.headers['accept-encoding'] = 'identity';
    final range = req.headers.value(HttpHeaders.rangeHeader);
    if (range != null) ask.headers['range'] = range;
    try {
      final answer = await client.send(ask).timeout(const Duration(seconds: 20));
      if (answer.statusCode >= 300 && answer.statusCode < 400) {
        // Not followed: the server is the only place videos come from.
        await answer.stream.drain<void>();
        res.statusCode = HttpStatus.badGateway;
        await res.close();
        return;
      }
      res.statusCode = answer.statusCode;
      for (final h in const ['content-type', 'content-length', 'content-range', 'accept-ranges', 'last-modified', 'etag']) {
        final v = answer.headers[h];
        if (v != null) res.headers.set(h, v);
      }
      // Sent as it comes: a video can be big.
      res.contentLength = int.tryParse(answer.headers['content-length'] ?? '') ?? -1;
      await res.addStream(answer.stream);
      await res.close();
    } on Object {
      // The player stopped (seeking, closing) or the server went away.
      try {
        res.statusCode = HttpStatus.badGateway;
      } on Object {
        // Already started sending.
      }
      try {
        await res.close();
      } on Object {
        // Gone.
      }
    }
  }

  Future<void> close() async {
    await _server?.close(force: true);
    _server = null;
    _starting = null;
    _videos.clear();
  }
}
