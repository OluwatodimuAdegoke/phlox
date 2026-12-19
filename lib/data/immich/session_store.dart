import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The Immich login session: the token the server handed back at sign-in.
/// The password is never kept.
class Session {
  const Session({required this.token, required this.email, this.userId = '', this.server = ''});

  final String token;
  final String email;

  /// The Immich account's id: tells one account from another.
  final String userId;

  /// The server signed in to (its home address, as typed).
  final String server;

  /// Which account's photos these are: the same id on the same server.
  String get account => userId.isEmpty ? '' : '$server|$userId';

  Map<String, Object?> toJson() => {'token': token, 'email': email, 'userId': userId, 'server': server};

  static Session? fromJson(String? text) {
    if (text == null) return null;
    try {
      final j = jsonDecode(text) as Map<String, Object?>;
      final token = j['token'], email = j['email'], user = j['userId'], server = j['server'];
      if (token is! String || token.isEmpty) return null;
      return Session(token: token, email: email is String ? email : '', userId: user is String ? user : '', server: server is String ? server : '');
    } on Object {
      return null;
    }
  }

  // Never print the token.
  @override
  String toString() => 'Session($email)';
}

abstract interface class SessionStore {
  Future<Session?> read();
  Future<void> write(Session session);
  Future<void> clear();
}

/// Kept in memory only: tests and previews.
class MemorySessionStore implements SessionStore {
  Session? _session;

  @override
  Future<Session?> read() async => _session;

  @override
  Future<void> write(Session session) async => _session = session;

  @override
  Future<void> clear() async => _session = null;
}

/// Android's secure storage: encrypted with a key from the phone's
/// Keystore, readable only by Thread, not in backups.
class SecureSessionStore implements SessionStore {
  SecureSessionStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  static const _key = 'immich_session';
  Session? _cached;
  var _loaded = false;

  @override
  Future<Session?> read() async {
    if (!_loaded) {
      _cached = Session.fromJson(await _storage.read(key: _key));
      _loaded = true;
    }
    return _cached;
  }

  @override
  Future<void> write(Session session) async {
    await _storage.write(key: _key, value: jsonEncode(session.toJson()));
    _cached = session;
    _loaded = true;
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _key);
    _cached = null;
    _loaded = true;
  }
}
