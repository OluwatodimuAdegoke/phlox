import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models.dart';
import '../repositories.dart';
import 'net_rules.dart';
import 'session_store.dart';

/// Until a [NetGuard] is given: the rules with no locked addresses.
Future<String?> defaultAllowed(Uri uri) => NetGuard(addresses: () => const []).check(uri);

/// The real Immich server: is it there, signing in and out, and whether
/// the login session still works.
class ImmichServer implements ServerSource, UploadServer, LibraryServer {
  /// [client] should come from [NetGuard.client], so every connection is
  /// checked where it's made; [allowed] is the same check asked first, for
  /// a message to show.
  ImmichServer({required this.sessions, http.Client? client, this.allowed = defaultAllowed}) : _client = client ?? http.Client();

  final SessionStore sessions;
  final http.Client _client;

  /// The address rules (swappable in tests).
  final Future<String?> Function(Uri uri) allowed;

  static const _quick = Duration(seconds: 3);
  static const _slow = Duration(seconds: 12);

  // How the phone shows up in Immich under Account Settings, Authorized
  // Devices.
  static const _device = {'deviceModel': 'Phlox', 'deviceType': 'Android'};

  Uri _api(String address, String path) => Uri.parse('${normalizeAddress(address)}/api$path');

  /// Headers every request carries.
  static Map<String, String> _headers({String? token, String accept = 'application/json'}) => {
        'accept': accept,
        'user-agent': 'Phlox (Android)',
        if (token != null) 'authorization': 'Bearer $token',
      };

  /// A request to [uri], after the private-address rule. Every request is
  /// made here, so none can skip the rule. Redirects are not followed: one
  /// could carry the session to an address the rule never saw.
  Future<http.Request> _request(String method, Uri uri, {String? token, Object? json, String accept = 'application/json', Map<String, String> extra = const {}}) async {
    final refused = await allowed(uri);
    if (refused != null) throw NotAllowed(refused);
    final req = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll(_headers(token: token, accept: accept))
      ..headers.addAll(extra);
    if (json != null) {
      req.headers['content-type'] = 'application/json';
      req.body = jsonEncode(json);
    }
    return req;
  }

  /// Sends one request and reads the whole answer.
  Future<http.Response> _send(String method, Uri uri, {String? token, Object? json, Map<String, String> extra = const {}, Duration timeout = _quick, int maxBytes = 20 * 1000 * 1000}) async {
    final req = await _request(method, uri, token: token, json: json, extra: extra);
    final streamed = await _client.send(req).timeout(timeout);
    return readCapped(streamed, maxBytes: maxBytes).timeout(timeout);
  }

  /// Sends one request and hands back the answer as it arrives.
  Future<http.StreamedResponse> _open(String method, Uri uri, {Object? json, String accept = 'application/json'}) async {
    final req = await _request(method, uri, token: await _token(), json: json, accept: accept);
    final r = await _client.send(req).timeout(_slow);
    if (r.statusCode == 401) {
      await r.stream.drain<void>();
      throw const SignedOutException();
    }
    if (r.statusCode != 200) {
      await r.stream.drain<void>();
      throw StateError('server said ${r.statusCode}');
    }
    return r;
  }

  static Object? _json(http.Response r) {
    try {
      return jsonDecode(r.body);
    } on Object {
      return null;
    }
  }

  @override
  Future<ServerCheck> check(String address) async {
    final Uri uri;
    try {
      uri = _api(address, '/server/ping');
    } on FormatException {
      return const ServerCheck(ok: false, error: "that doesn't look like an address");
    }
    final refused = await allowed(uri);
    if (refused != null) return ServerCheck(ok: false, error: refused);
    final clock = Stopwatch()..start();
    try {
      final ping = await _send('GET', uri);
      final millis = clock.elapsedMilliseconds;
      final pong = _json(ping);
      if (ping.statusCode != 200 || pong is! Map || pong['res'] != 'pong') {
        return const ServerCheck(ok: false, error: "something answered, but it isn't immich");
      }
      final v = _json(await _send('GET', _api(address, '/server/version')));
      final version = v is Map ? '${v['major']}.${v['minor']}.${v['patch']}' : '?';
      return ServerCheck(ok: true, version: version, millis: millis);
    } on TimeoutException {
      return const ServerCheck(ok: false, error: 'no answer');
    } on Object {
      return const ServerCheck(ok: false, error: 'no answer');
    }
  }

  @override
  Future<String?> signIn(String address, String email, String password) async {
    if (!email.contains('@')) return "that email doesn't look right";
    if (password.isEmpty) return 'enter your password';
    final uri = _api(address, '/auth/login');
    final refused = await allowed(uri);
    if (refused != null) return refused;
    try {
      final r = await _send('POST', uri, json: {'email': email, 'password': password}, extra: _device, timeout: _slow);
      final body = _json(r);
      if (r.statusCode == 200 || r.statusCode == 201) {
        final token = body is Map ? body['accessToken'] : null;
        if (token is! String || token.isEmpty) return 'the server answered oddly; try again';
        await sessions.write(Session(
          token: token,
          email: body is Map && body['userEmail'] is String ? body['userEmail'] as String : email,
          userId: body is Map && body['userId'] is String ? body['userId'] as String : '',
        ));
        return null;
      }
      if (r.statusCode == 401) return 'wrong email or password';
      if (r.statusCode == 400) return "that email doesn't look right";
      return 'the server said no (${r.statusCode})';
    } on Object {
      return "can't reach your server";
    }
  }

  @override
  Future<bool?> stillSignedIn(String address) async {
    final s = await sessions.read();
    if (s == null) return false;
    try {
      final r = await _send('POST', _api(address, '/auth/validateToken'), token: s.token);
      if (r.statusCode == 401) {
        // Ended on the server (signed out there, or expired).
        await sessions.clear();
        return false;
      }
      final body = _json(r);
      if (r.statusCode == 200 && body is Map && body['authStatus'] == true) return true;
      return null;
    } on Object {
      return null; // can't tell right now
    }
  }

  @override
  Future<void> signOut(String? address) async {
    final s = await sessions.read();
    await sessions.clear();
    if (s == null || address == null) return;
    // End the session on the server too, if it's there. Best effort.
    try {
      await _send('POST', _api(address, '/auth/logout'), token: s.token);
    } on Object {
      // The phone forgets it either way.
    }
  }

  @override
  Future<String?> get account async {
    final a = (await sessions.read())?.account;
    return a == null || a.isEmpty ? null : a;
  }

  @override
  Future<String?> get signedInAs async => (await sessions.read())?.email;

  /// How full the server is, and your quota; null when it can't be told.
  Future<ServerSpace?> space(String address) async {
    try {
      // Both at once.
      final (diskReply, meReply) = await (_authed('GET', address, '/server/storage', timeout: _quick), _authed('GET', address, '/users/me', timeout: _quick)).wait;
      final disk = _json(diskReply);
      final me = _json(meReply);
      if (disk is! Map || disk['diskSizeRaw'] is! num || disk['diskUseRaw'] is! num) return null;
      final quota = me is Map ? me['quotaSizeInBytes'] : null;
      final quotaUsed = me is Map ? me['quotaUsageInBytes'] : null;
      return ServerSpace(
        used: (disk['diskUseRaw'] as num).toInt(),
        total: (disk['diskSizeRaw'] as num).toInt(),
        quota: quota is num && quota > 0 ? quota.toInt() : null,
        quotaUsed: quotaUsed is num ? quotaUsed.toInt() : null,
      );
    } on Object {
      return null;
    }
  }

  /// How many days the server keeps trashed photos (an Immich setting);
  /// null when it can't be told.
  Future<int?> trashDays(String address) async {
    try {
      final config = _json(await _authed('GET', address, '/server/config', timeout: _quick));
      final days = config is Map ? config['trashDays'] : null;
      return days is num ? days.toInt() : null;
    } on Object {
      return null;
    }
  }

  @override
  Future<Map<String, (Verdict, String?)>?> whichToSend(String address, Map<String, String> checksums) async {
    final s = await sessions.read();
    if (s == null) return null;
    final uri = _api(address, '/assets/bulk-upload-check');
    final r = await _send(
      'POST',
      uri,
      token: s.token,
      json: {
        'assets': [for (final e in checksums.entries) {'id': e.key, 'checksum': e.value}],
      },
      timeout: _slow,
    );
    if (r.statusCode == 401) return null;
    if (r.statusCode != 200) throw StateError('server said ${r.statusCode}');
    final body = _json(r);
    final out = <String, (Verdict, String?)>{};
    for (final item in (body is Map && body['results'] is List ? body['results'] as List : const [])) {
      if (item is! Map || item['id'] is! String) continue;
      final id = item['id'] as String;
      out[id] = switch ((item['action'], item['reason'])) {
        ('accept', _) => (Verdict.send, null),
        ('reject', 'duplicate') => (Verdict.have, item['assetId'] as String?),
        _ => (Verdict.cannot, null),
      };
    }
    return out;
  }

  @override
  Future<UploadResult> upload(String address, UploadItem item, void Function(double progress) progress) async {
    final s = await sessions.read();
    if (s == null) return const SignedOut();
    final uri = _api(address, '/assets');
    final refused = await allowed(uri);
    if (refused != null) return NotSent(refused);
    final file = File(item.path);
    final int length;
    try {
      length = await file.length();
    } on Object {
      return const NotSent("can't read the file on the phone", giveUp: true);
    }
    var sent = 0;
    var moved = DateTime.now();
    final counted = file.openRead().map((chunk) {
      sent += chunk.length;
      moved = DateTime.now();
      progress(length == 0 ? 1 : sent / length);
      return chunk;
    });
    // No overall limit, so a big video on a slow link can take as long as
    // it needs. It gives up only when nothing has moved for a while: 3
    // minutes while sending, 10 once sent (Immich may still be reading it).
    final stalled = Completer<void>();
    final watch = Timer.periodic(const Duration(seconds: 15), (_) {
      final quiet = DateTime.now().difference(moved);
      if (quiet > (sent >= length ? const Duration(minutes: 10) : const Duration(minutes: 3)) && !stalled.isCompleted) stalled.complete();
    });
    final req = http.AbortableMultipartRequest('POST', uri, abortTrigger: stalled.future)
      ..followRedirects = false
      ..headers.addAll(_headers(token: s.token))
      // Lets the server spot a duplicate before reading the whole file.
      ..headers['x-immich-checksum'] = item.checksum
      ..fields.addAll({
        'fileCreatedAt': item.createdAt.toUtc().toIso8601String(),
        'fileModifiedAt': item.modifiedAt.toUtc().toIso8601String(),
        'filename': item.name,
        if (item.isVideo) 'duration': '${item.durationMs}',
      })
      ..files.add(http.MultipartFile('assetData', counted, length, filename: item.name));
    try {
      final streamed = await _client.send(req);
      final r = await readCapped(streamed, maxBytes: 100 * 1000).timeout(_slow);
      final body = _json(r);
      final id = body is Map ? body['id'] : null;
      if ((r.statusCode == 200 || r.statusCode == 201) && id is String) return Sent(id, duplicate: body is Map && body['status'] == 'duplicate');
      if (r.statusCode == 401) return const SignedOut();
      if (r.statusCode == 413) return const NotSent('too big for the server', giveUp: true);
      if (r.statusCode == 400) return const NotSent('the server refused this file', giveUp: true);
      return NotSent('the server said ${r.statusCode}');
    } on http.RequestAbortedException {
      return const NotSent('the server stopped answering');
    } on TimeoutException {
      return const NotSent('the server stopped answering');
    } on Object {
      return const NotSent('lost the connection');
    } finally {
      watch.cancel();
    }
  }

  // ── The library ──

  Future<String> _token() async {
    final s = await sessions.read();
    if (s == null) throw const SignedOutException();
    return s.token;
  }

  Future<http.Response> _authed(String method, String address, String path, {Object? json, Duration timeout = _slow}) async {
    final uri = _api(address, path);
    final r = await _send(method, uri, token: await _token(), json: json, timeout: timeout);
    if (r.statusCode == 401) throw const SignedOutException();
    if (r.statusCode >= 300) throw StateError('server said ${r.statusCode}');
    return r;
  }

  @override
  Future<void> syncStream(String address, List<String> types, Future<void> Function(List<SyncLine> lines) onBatch, {bool reset = false}) async {
    final r = await _open('POST', _api(address, '/sync/stream'), json: {'types': types, if (reset) 'reset': true}, accept: 'application/jsonlines+json');
    var rest = '';
    var lines = <SyncLine>[];
    SyncLine? parse(String l) {
      if (l.trim().isEmpty) return null;
      final j = jsonDecode(l);
      if (j is! Map || j['type'] is! String || j['ack'] is! String) return null;
      return (type: j['type'] as String, data: j['data'] is Map ? (j['data'] as Map).cast<String, Object?>() : const {}, ack: j['ack'] as String);
    }

    // No overall timeout: a first sync of a big library takes a while. A
    // stall of 2 minutes ends it.
    await for (final chunk in r.stream.transform(utf8.decoder).timeout(const Duration(minutes: 2))) {
      final parts = (rest + chunk).split('\n');
      rest = parts.removeLast();
      // One line is one photo or album: never this big.
      if (rest.length > 4 * 1000 * 1000) throw const NotAllowed('the server sent far too much');
      for (final l in parts) {
        final line = parse(l);
        if (line != null) lines.add(line);
      }
      if (lines.length >= 500) {
        await onBatch(lines);
        lines = [];
      }
    }
    final last = parse(rest);
    if (last != null) lines.add(last);
    if (lines.isNotEmpty) await onBatch(lines);
  }

  @override
  Future<void> syncAck(String address, List<String> acks) async {
    if (acks.isEmpty) return;
    await _authed('POST', address, '/sync/ack', json: {'acks': acks});
  }

  @override
  Future<void> syncForget(String address) => _authed('DELETE', address, '/sync/ack', json: const <String, Object>{});

  @override
  Future<List<int>?> image(String address, String id, ImageSize size) async {
    final uri = _api(address, '/assets/$id/thumbnail').replace(queryParameters: {'size': size.name});
    final r = await _send('GET', uri, token: await _token(), extra: const {'accept': 'image/*'}, timeout: _slow, maxBytes: 50 * 1000 * 1000);
    if (r.statusCode == 401) throw const SignedOutException();
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) throw StateError('server said ${r.statusCode}');
    return r.bodyBytes;
  }

  @override
  Future<(Uri, Map<String, String>)> video(String address, String id) async {
    final uri = _api(address, '/assets/$id/video/playback');
    final refused = await allowed(uri);
    if (refused != null) throw NotAllowed(refused);
    return (uri, _headers(token: await _token(), accept: '*/*'));
  }

  @override
  Future<void> setFavorite(String address, Set<String> ids, bool on) => _authed('PUT', address, '/assets', json: {'ids': ids.toList(), 'isFavorite': on});

  @override
  Future<void> restore(String address, Set<String> ids) => _authed('POST', address, '/trash/restore/assets', json: {'ids': ids.toList()});

  @override
  Future<void> deleteForGood(String address, Set<String> ids) => _authed('DELETE', address, '/assets', json: {'ids': ids.toList(), 'force': true});

  @override
  Future<List<String>> smartSearch(String address, String query, {bool videos = false}) async {
    final r = await _authed('POST', address, '/search/smart', json: {'query': query, 'size': 200, 'type': videos ? 'VIDEO' : 'IMAGE'});
    final body = _json(r);
    final items = body is Map && body['assets'] is Map && (body['assets'] as Map)['items'] is List ? (body['assets'] as Map)['items'] as List : const [];
    return [for (final i in items) if (i is Map && i['id'] is String) i['id'] as String];
  }

  @override
  Future<void> trash(String address, Set<String> ids) => _authed('DELETE', address, '/assets', json: {'ids': ids.toList()});

  @override
  Future<void> addToAlbum(String address, String albumId, Set<String> ids) => _authed('PUT', address, '/albums/$albumId/assets', json: {'ids': ids.toList()});

  @override
  Future<String> createAlbum(String address, String name, Set<String> ids) async {
    final r = await _authed('POST', address, '/albums', json: {'albumName': name, if (ids.isNotEmpty) 'assetIds': ids.toList()});
    final j = _json(r);
    if (j is Map && j['id'] is String) return j['id'] as String;
    throw StateError('no album id');
  }

  @override
  Future<void> original(String address, String id, File to) async {
    final r = await _open('GET', _api(address, '/assets/$id/original'), accept: '*/*');
    // Written next to it, then renamed: a cut-off download never looks done.
    final part = File('${to.path}.part');
    final sink = part.openWrite();
    try {
      await r.stream.timeout(const Duration(minutes: 2)).pipe(sink);
      await part.rename(to.path);
    } on Object {
      await sink.close();
      if (await part.exists()) await part.delete();
      rethrow;
    }
  }

}
