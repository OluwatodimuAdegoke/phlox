import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:thread/data/connection.dart';
import 'package:thread/data/immich/immich_server.dart';
import 'package:thread/data/immich/net_rules.dart';
import 'package:thread/data/immich/session_store.dart';
import 'package:thread/data/models.dart';
import 'package:thread/data/providers.dart';
import 'package:thread/data/repositories.dart';

/// A pretend Immich. Remembers what it was sent.
class FakeImmich {
  final sent = <http.Request>[];
  var password = 'right';
  var tokenValid = true;

  late final client = MockClient((req) async {
    sent.add(req);
    final p = req.url.path;
    return switch (p) {
      '/api/server/ping' => http.Response('{"res":"pong"}', 200),
      '/api/server/version' => http.Response('{"major":3,"minor":4,"patch":2}', 200),
      '/api/auth/login' => (jsonDecode(req.body) as Map)['password'] == password
          ? http.Response('{"accessToken":"tok-123","userEmail":"me@home.lan","userId":"u-1"}', 201)
          : http.Response('{"message":"Incorrect email or password"}', 401),
      '/api/auth/validateToken' => tokenValid && req.headers['authorization'] == 'Bearer tok-123'
          ? http.Response('{"authStatus":true}', 200)
          : http.Response('{"message":"Invalid user token"}', 401),
      '/api/auth/logout' => http.Response('{"successful":true}', 200),
      _ => http.Response('nope', 404),
    };
  });
}

void main() {
  group('plain http only on private addresses', () {
    Future<String?> rule(String a, {Links? links}) => checkAllowed(Uri.parse(a), links: () async => links, lookup: (host) async => switch (host) {
          'photos.local' => [InternetAddress('192.168.1.20')],
          'example.com' => [InternetAddress('93.184.216.34')],
          _ => throw const SocketException('no such host'),
        });

    test('home network and tailscale are fine', () async {
      for (final a in [
        'http://192.168.1.20:2283',
        'http://192.168.1.20:2283',
        'http://172.20.0.5',
        'http://100.100.1.20:2283',
        'http://[fd7a:115c:a1e0::1]:2283',
        'http://photos.local:2283',
      ]) {
        expect(await rule(a), isNull, reason: a);
      }
    });

    test('tailscale needs the vpn on; home addresses need wi-fi', () async {
      const mobile = (wifi: false, vpn: false), mobileVpn = (wifi: false, vpn: true), wifi = (wifi: true, vpn: false);
      // Without Tailscale, 100.64/10 on mobile data is the carrier's network.
      expect(await rule('http://100.100.1.20:2283', links: mobile), contains('tailscale is off'));
      expect(await rule('http://100.100.1.20:2283', links: wifi), contains('tailscale is off'));
      expect(await rule('http://100.100.1.20:2283', links: mobileVpn), isNull);
      expect(await rule('http://192.168.1.20:2283', links: mobile), contains('wi-fi'));
      expect(await rule('http://photos.local:2283', links: wifi), isNull);
      expect(await rule('http://192.168.1.20:2283', links: mobileVpn), isNull);
      expect(await rule('http://127.0.0.1:2283', links: mobile), isNull);
      expect(await rule('https://photos.example.com', links: mobile), isNull);
    });

    test('the public internet needs https', () async {
      for (final a in ['http://93.184.216.34', 'http://8.8.8.8:2283', 'http://example.com', 'http://172.32.0.1', 'http://100.128.0.1']) {
        expect(await rule(a), contains('use https'), reason: a);
      }
      expect(await rule('https://example.com'), isNull);
      expect(await rule('http://nowhere.lan'), contains("can't find"));
    });
  });

  group('immich server', () {
    late FakeImmich fake;
    late MemorySessionStore store;
    late ImmichServer server;
    setUp(() {
      fake = FakeImmich();
      store = MemorySessionStore();
      server = ImmichServer(sessions: store, client: fake.client);
    });

    test('check reports the version', () async {
      final r = await server.check('192.168.1.20:2283');
      expect(r.ok, isTrue);
      expect(r.version, '3.4.2');
      expect(fake.sent.first.url.toString(), 'http://192.168.1.20:2283/api/server/ping');
    });

    test('check refuses plain http to a public address without sending anything', () async {
      final r = await server.check('http://8.8.8.8:2283');
      expect(r.ok, isFalse);
      expect(fake.sent, isEmpty);
    });

    test('sign in keeps the session, never the password', () async {
      expect(await server.signIn('http://192.168.1.20:2283', 'me@home.lan', 'wrong'), 'wrong email or password');
      expect(await store.read(), isNull);
      expect(await server.signIn('http://192.168.1.20:2283', 'me@home.lan', 'right'), isNull);
      final s = (await store.read())!;
      expect(s.token, 'tok-123');
      expect(await server.account, 'u-1', reason: 'which account: the same whichever address was used');
      expect(s.email, 'me@home.lan');
      expect(jsonEncode(s.toJson()), isNot(contains('right')));
      expect(s.toString(), isNot(contains('tok-123')), reason: 'never print the token');
      // Login says which device this is (shown in Immich's device list).
      expect(fake.sent.last.headers['deviceModel'], 'Thread');
    });

    test('a session the server ended is forgotten', () async {
      await server.signIn('http://192.168.1.20:2283', 'me@home.lan', 'right');
      expect(await server.stillSignedIn('http://192.168.1.20:2283'), isTrue);
      fake.tokenValid = false;
      expect(await server.stillSignedIn('http://192.168.1.20:2283'), isFalse);
      expect(await store.read(), isNull);
    });

    test('no answer does not sign you out', () async {
      await server.signIn('http://192.168.1.20:2283', 'me@home.lan', 'right');
      final offline = ImmichServer(sessions: store, client: MockClient((_) async => throw const SocketException('down')));
      expect(await offline.stillSignedIn('http://192.168.1.20:2283'), isNull);
      expect(await store.read(), isNotNull);
    });

    test('sign out ends the session on the server too', () async {
      await server.signIn('http://192.168.1.20:2283', 'me@home.lan', 'right');
      await server.signOut('http://192.168.1.20:2283');
      expect(await store.read(), isNull);
      expect(fake.sent.last.url.path, '/api/auth/logout');
      expect(fake.sent.last.headers['authorization'], 'Bearer tok-123');
    });
  });

  group('uploads', () {
    test('asks which to send, then uploads with the fingerprint', () async {
      final store = MemorySessionStore();
      await store.write(const Session(token: 'tok-123', email: 'me@home.lan'));
      late http.BaseRequest got;
      var body = '';
      final client = MockClient.streaming((req, bytes) async {
        got = req;
        body = String.fromCharCodes(await bytes.expand((b) => b).toList());
        if (req.url.path == '/api/assets/bulk-upload-check') {
          return http.StreamedResponse(
              Stream.value(utf8.encode('{"results":[{"id":"a","action":"accept"},{"id":"b","action":"reject","reason":"duplicate","assetId":"r-b"},{"id":"c","action":"reject","reason":"unsupported-format"}]}')),
              200);
        }
        return http.StreamedResponse(Stream.value(utf8.encode('{"id":"r-a","status":"created"}')), 201);
      });
      final server = ImmichServer(sessions: store, client: client);
      final v = (await server.whichToSend('http://192.168.1.20:2283', {'a': 'x', 'b': 'y', 'c': 'z'}))!;
      expect(v['a']!.$1, Verdict.send);
      expect(v['b'], (Verdict.have, 'r-b'));
      expect(v['c']!.$1, Verdict.cannot);

      final dir = await Directory.systemTemp.createTemp('thread');
      addTearDown(() => dir.delete(recursive: true));
      final f = File('${dir.path}/IMG_1.jpg')..writeAsBytesSync(List.filled(1000, 7));
      final progress = <double>[];
      final r = await server.upload(
        'http://192.168.1.20:2283',
        UploadItem(id: 'a', path: f.path, name: 'IMG_1.jpg', createdAt: DateTime.utc(2026, 12, 18, 9), modifiedAt: DateTime.utc(2026, 12, 18, 9), checksum: 'abc'),
        progress.add,
      );
      expect(r, isA<Sent>());
      expect((r as Sent).remoteId, 'r-a');
      expect(got.url.path, '/api/assets');
      expect(got.headers['x-immich-checksum'], 'abc');
      expect(got.headers['authorization'], 'Bearer tok-123');
      expect(body, contains('name="fileCreatedAt"'));
      expect(body, contains('2026-12-18T09:00:00.000Z'));
      expect(body, contains('filename="IMG_1.jpg"'));
      expect(progress.last, 1.0);
    });

    test('an ended session and a missing file are told apart', () async {
      final store = MemorySessionStore();
      await store.write(const Session(token: 't', email: 'e'));
      final server = ImmichServer(sessions: store, client: MockClient((_) async => http.Response('{}', 401)));
      expect(await server.whichToSend('http://10.0.0.2', {'a': 'x'}), isNull);
      final r = await server.upload('http://10.0.0.2', UploadItem(id: 'a', path: '/nope/missing.jpg', name: 'm.jpg', createdAt: DateTime(2026), modifiedAt: DateTime(2026), checksum: 'x'), (_) {});
      expect(r, isA<NotSent>());
      expect((r as NotSent).giveUp, isTrue);
    });
  });

  group('home or away', () {
    ProviderContainer make(ServerSource server) {
      final c = ProviderContainer(overrides: [serverSourceProvider.overrideWithValue(server)]);
      addTearDown(c.dispose);
      return c;
    }

    test('home wins when both answer, else tailscale', () async {
      final c = make(_Answers({'100.100.1.20'}));
      var conn = await c.read(connectionProvider.notifier).look();
      expect(conn.place, Place.away, reason: 'only the away address answers');
      final c2 = make(_Answers({'192.168.1.20', '100.100.1.20'}));
      conn = await c2.read(connectionProvider.notifier).look();
      expect(conn.place, Place.home);
      expect(conn.address, 'http://192.168.1.20:2283');
      final c3 = make(_Answers({}));
      conn = await c3.read(connectionProvider.notifier).look();
      expect(conn.connected, isFalse);
    });

    test('an ended session is noticed', () async {
      final server = _Answers({'192.168.1.20', '100.100.1.20'})..ended = true;
      final c = make(server);
      final conn = await c.read(connectionProvider.notifier).look();
      expect(conn.sessionEnded, isTrue);
    });
  });
}

/// Answers only for the hosts given. (Test settings: home 192.168.1.20, away 100.100.1.20.)
class _Answers implements ServerSource {
  _Answers(this.up);
  final Set<String> up;
  var ended = false;

  @override
  Future<ServerCheck> check(String address) async {
    final host = Uri.parse(normalizeAddress(address)).host;
    return up.contains(host) ? const ServerCheck(ok: true, version: '3.4.2', millis: 5) : const ServerCheck(ok: false, error: 'no answer');
  }

  @override
  Future<bool?> stillSignedIn(String address) async => !ended;
  @override
  Future<String?> signIn(String address, String email, String password) async => null;
  @override
  Future<void> signOut(String? address) async {}
  @override
  Future<String?> get account async => 'test|me';
  @override
  Future<String?> get signedInAs async => null;
}
