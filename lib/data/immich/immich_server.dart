import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models.dart';
import '../repositories.dart';
import 'net_rules.dart';
import 'session_store.dart';

/// The real Immich server: is it there, signing in and out, and whether
/// the login session still works.
class ImmichServer implements ServerSource, UploadServer {
  ImmichServer({required this.sessions, http.Client? client, this.allowed = checkAllowed}) : _client = client ?? http.Client();

  final SessionStore sessions;
  final http.Client _client;

  /// The private-address rule (swappable in tests).
  final Future<String?> Function(Uri uri) allowed;

  static const _quick = Duration(seconds: 3);
  static const _slow = Duration(seconds: 12);

  // How the phone shows up in Immich under Account Settings, Authorized
  // Devices.
  static const _device = {'deviceModel': 'Thread', 'deviceType': 'Android'};

  Uri _api(String address, String path) => Uri.parse('${normalizeAddress(address)}/api$path');

  /// Sends one request. Redirects are not followed: one could carry the
  /// session to an address the private-address rule never saw.
  Future<http.Response> _send(String method, Uri uri, {String? token, Object? json, Map<String, String> extra = const {}, Duration timeout = _quick}) async {
    final req = http.Request(method, uri)
      ..followRedirects = false
      ..headers['accept'] = 'application/json'
      ..headers['user-agent'] = 'Thread (Android)';
    req.headers.addAll(extra);
    if (token != null) req.headers['authorization'] = 'Bearer $token';
    if (json != null) {
      req.headers['content-type'] = 'application/json';
      req.body = jsonEncode(json);
    }
    final streamed = await _client.send(req).timeout(timeout);
    return http.Response.fromStream(streamed).timeout(timeout);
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
        await sessions.write(Session(token: token, email: body is Map && body['userEmail'] is String ? body['userEmail'] as String : email));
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
  Future<bool> get hasSession async => await sessions.read() != null;

  @override
  Future<String?> get signedInAs async => (await sessions.read())?.email;

  // The graph helper on the Pi comes in step 10.
  @override
  bool? get helperRunning => null;

  @override
  Future<Map<String, (Verdict, String?)>?> whichToSend(String address, Map<String, String> checksums) async {
    final s = await sessions.read();
    if (s == null) return null;
    final uri = _api(address, '/assets/bulk-upload-check');
    if (await allowed(uri) != null) throw StateError('address not allowed');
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
    final counted = file.openRead().map((chunk) {
      sent += chunk.length;
      progress(length == 0 ? 1 : sent / length);
      return chunk;
    });
    final req = http.MultipartRequest('POST', uri)
      ..followRedirects = false
      ..headers.addAll({
        'accept': 'application/json',
        'user-agent': 'Thread (Android)',
        'authorization': 'Bearer ${s.token}',
        // Lets the server spot a duplicate before reading the whole file.
        'x-immich-checksum': item.checksum,
      })
      ..fields.addAll({
        'fileCreatedAt': item.createdAt.toUtc().toIso8601String(),
        'fileModifiedAt': item.modifiedAt.toUtc().toIso8601String(),
        'filename': item.name,
        if (item.isVideo) 'duration': '${item.durationMs}',
      })
      ..files.add(http.MultipartFile('assetData', counted, length, filename: item.name));
    try {
      // Big videos take a while; give up only when nothing moves for long.
      final streamed = await _client.send(req).timeout(const Duration(minutes: 30));
      final r = await http.Response.fromStream(streamed).timeout(_slow);
      final body = _json(r);
      final id = body is Map ? body['id'] : null;
      if ((r.statusCode == 200 || r.statusCode == 201) && id is String) return Sent(id, duplicate: body is Map && body['status'] == 'duplicate');
      if (r.statusCode == 401) return const SignedOut();
      if (r.statusCode == 413) return const NotSent('too big for the server', giveUp: true);
      if (r.statusCode == 400) return const NotSent('the server refused this file', giveUp: true);
      return NotSent('the server said ${r.statusCode}');
    } on TimeoutException {
      return const NotSent('the server stopped answering');
    } on Object {
      return const NotSent('lost the connection');
    }
  }
}
