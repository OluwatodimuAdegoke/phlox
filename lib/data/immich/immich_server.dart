import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models.dart';
import '../repositories.dart';
import 'net_rules.dart';
import 'session_store.dart';

/// The real Immich server: is it there, signing in and out, and whether
/// the login session still works.
class ImmichServer implements ServerSource {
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
}
