import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:phlox/data/connection.dart';
import 'package:phlox/data/immich/immich_server.dart';
import 'package:phlox/data/immich/net_rules.dart';
import 'package:phlox/data/immich/session_store.dart';
import 'package:phlox/data/models.dart';
import 'package:phlox/data/providers.dart';
import 'package:phlox/data/repositories.dart';
import 'package:phlox/data/settings/settings.dart';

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
  group('the address rules', () {
    // The phone at home: Wi-Fi on 192.168.1.x, Tailscale on 100.84.x
    // (its own address alone, routing Tailscale's range).
    Link link(String name, LinkKind kind, String ip, int prefix, [List<(String, int)> routes = const []]) => (
          name: name,
          kind: kind,
          addresses: [(address: InternetAddress(ip), prefix: prefix)],
          routes: [for (final (r, n) in routes) (address: InternetAddress(r), prefix: n)],
        );
    final wifi = link('wlan0', LinkKind.wifi, '192.168.1.34', 24);
    final tailscale = link('tun0', LinkKind.vpn, '100.84.10.2', 32, [('100.64.0.0', 10)]);
    final mobile = link('rmnet_data0', LinkKind.mobile, '100.70.3.9', 30);
    // Everything through the VPN, including the split trick for 0.0.0.0/0.
    final commercialVpn = link('tun0', LinkKind.vpn, '10.5.0.2', 16, [('0.0.0.0', 0), ('0.0.0.0', 1), ('128.0.0.0', 1)]);
    Future<String?> rule(String a, {List<Link>? on, List<ServerAddress> addresses = const [], WifiNetwork? network}) => NetGuard(
          addresses: () => addresses,
          wifi: _Wifi(network),
          links: () async => on ?? [wifi, tailscale],
          lookup: (host) async => switch (host) {
            'photos.local' => [InternetAddress('192.168.1.20')],
            'example.com' => [InternetAddress('93.184.216.34')],
            _ => throw const SocketException('no such host'),
          },
        ).check(Uri.parse(a));

    test('addresses on a network the phone is on are fine', () async {
      for (final a in ['http://192.168.1.20:2283', 'http://photos.local:2283', 'http://100.100.1.20:2283', 'http://127.0.0.1:2283', 'https://photos.example.com']) {
        expect(await rule(a), isNull, reason: a);
      }
    });

    test("a home network's real size counts", () async {
      // eero's 192.168.4.0/22: the phone on .4, the server on .5.
      expect(await rule('http://192.168.5.20:2283', on: [link('wlan0', LinkKind.wifi, '192.168.4.10', 22)]), isNull);
      expect(await rule('http://192.168.8.20:2283', on: [link('wlan0', LinkKind.wifi, '192.168.4.10', 22)]), contains('not on a network'));
      expect(await rule('http://10.0.7.2:2283', on: [link('eth0', LinkKind.ethernet, '10.0.1.5', 16)]), isNull);
      // A network wider than its private block isn't a home network.
      expect(await rule('http://10.0.0.5:2283', on: [link('wlan0', LinkKind.wifi, '10.9.9.9', 4)]), contains('not on a network'));
    });

    test('a vpn that routes to your home network counts', () async {
      // WireGuard / a Tailscale subnet router: the phone on 10.6.0.2,
      // the home network routed through it.
      final home = link('tun0', LinkKind.vpn, '10.6.0.2', 32, [('192.168.1.0', 24)]);
      expect(await rule('http://192.168.1.20:2283', on: [home]), isNull);
      expect(await rule('http://192.168.2.20:2283', on: [home]), contains('not on a network'));
      // Routes on Wi-Fi or mobile data aren't a vpn's.
      expect(await rule('http://192.168.1.20:2283', on: [link('rmnet0', LinkKind.mobile, '10.1.1.1', 30, [('192.168.1.0', 24)])]), contains('not on a network'));
    });

    test('plain http never goes into a network the phone is not on', () async {
      // Over mobile data the shared range is the carrier's.
      expect(await rule('http://100.100.1.20:2283', on: [mobile]), contains('not on a network'));
      expect(await rule('http://192.168.1.20:2283', on: [mobile]), contains('not on a network'));
      // A carrier's private address next to your server's still isn't yours.
      expect(await rule('http://10.20.30.40:2283', on: [link('rmnet_data0', LinkKind.mobile, '10.20.30.9', 24)]), contains('not on a network'));
      // A commercial VPN leads into its own network, not yours.
      expect(await rule('http://192.168.1.20:2283', on: [commercialVpn]), contains('not on a network'));
      expect(await rule('http://100.100.1.20:2283', on: [commercialVpn]), contains('not on a network'));
      // A Wi-Fi using the shared range (a hotel's) isn't Tailscale.
      expect(await rule('http://100.100.1.20:2283', on: [link('wlan0', LinkKind.wifi, '100.100.1.9', 24)]), contains('not on a network'));
      // Another home network with other numbers.
      expect(await rule('http://192.168.1.20:2283', on: [link('wlan0', LinkKind.wifi, '192.168.0.12', 24)]), contains('not on a network'));
      // https is fine anywhere.
      expect(await rule('https://photos.example.com', on: [mobile]), isNull);
    });

    test('link kinds from interface names', () {
      expect(kindOf('wlan0'), LinkKind.wifi);
      expect(kindOf('tun0'), LinkKind.vpn);
      expect(kindOf('rmnet_data2'), LinkKind.mobile);
      expect(kindOf('dummy0'), LinkKind.other);
    });

    test('a locked address is used only on its wi-fi', () async {
      const lock = [ServerAddress('http://192.168.1.20:2283', lock: WifiLock(name: 'blavkz'))];
      Future<String?> at(WifiNetwork? n) => rule('http://192.168.1.20:2283', addresses: lock, network: n);
      expect(await at((name: 'blavkz', why: null)), isNull);
      expect(await at((name: 'cafe', why: null)), contains('only used on blavkz'));
      expect(await at(null), contains('only used on blavkz'), reason: 'not on wi-fi');
      expect(await at((name: null, why: WifiHidden.permission)), contains('allow location'));
      expect(await at((name: null, why: WifiHidden.precise)), contains('precise'));
      expect(await at((name: null, why: WifiHidden.off)), contains('turn on location'));
      expect(await at((name: null, why: WifiHidden.hidden)), contains('until phlox is opened'));
      // The helper on the same host follows the same lock.
      expect(await rule('http://192.168.1.20:2290', addresses: lock, network: (name: 'cafe', why: null)), contains('only used on blavkz'));
      // Other addresses aren't affected.
      expect(await rule('http://100.100.1.20:2283', addresses: lock), isNull);
    });

    test('old settings carry over: home and away become the list', () {
      final s = AppSettings.fromJson({'homeAddress': 'http://192.168.1.20:2283', 'awayAddress': 'http://100.100.1.20:2283'});
      expect([for (final a in s.addresses) a.url], ['http://192.168.1.20:2283', 'http://100.100.1.20:2283']);
      // The same address twice is kept once.
      expect(AppSettings.fromJson({'homeAddress': 'http://192.168.1.20:2283', 'awayAddress': 'http://192.168.1.20:2283'}).addresses, hasLength(1));
      // A lock saved with routers (an earlier build) keeps its name.
      final locked = AppSettings.fromJson({
        'addresses': [
          {'url': 'http://192.168.1.20:2283', 'lock': {'name': 'blavkz', 'routers': ['a4:2b:b0:00:00:01']}},
        ],
      });
      expect(locked.addresses.single.lock?.name, 'blavkz');
      expect(AppSettings.fromJson(locked.toJson()).addresses.single.lock?.name, 'blavkz');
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
      server = ImmichServer(sessions: store, allowed: allowAll, client: fake.client);
    });

    test('check reports the version', () async {
      final r = await server.check('192.168.1.20:2283');
      expect(r.ok, isTrue);
      expect(r.version, '3.4.2');
      expect(fake.sent.first.url.toString(), 'http://192.168.1.20:2283/api/server/ping');
    });

    test('check refuses plain http to a public address without sending anything', () async {
      // With the real rules (the others here skip them).
      final r = await ImmichServer(sessions: store, client: fake.client).check('http://8.8.8.8:2283');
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
      expect(fake.sent.last.headers['deviceModel'], 'Phlox');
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
      final offline = ImmichServer(sessions: store, allowed: allowAll, client: MockClient((_) async => throw const SocketException('down')));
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
      final server = ImmichServer(sessions: store, allowed: allowAll, client: client);
      final v = (await server.whichToSend('http://192.168.1.20:2283', {'a': 'x', 'b': 'y', 'c': 'z'}))!;
      expect(v['a']!.$1, Verdict.send);
      expect(v['b'], (Verdict.have, 'r-b'));
      expect(v['c']!.$1, Verdict.cannot);

      final dir = await Directory.systemTemp.createTemp('phlox');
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
      final server = ImmichServer(sessions: store, allowed: allowAll, client: MockClient((_) async => http.Response('{}', 401)));
      expect(await server.whichToSend('http://10.0.0.2', {'a': 'x'}), isNull);
      final r = await server.upload('http://10.0.0.2', UploadItem(id: 'a', path: '/nope/missing.jpg', name: 'm.jpg', createdAt: DateTime(2026), modifiedAt: DateTime(2026), checksum: 'x'), (_) {});
      expect(r, isA<NotSent>());
      expect((r as NotSent).giveUp, isTrue);
    });
  });

  group('which address', () {
    ProviderContainer make(ServerSource server) {
      final c = ProviderContainer(overrides: [serverSourceProvider.overrideWithValue(server)]);
      addTearDown(c.dispose);
      return c;
    }

    test("a slow address later in the list doesn't hold up one that answered", () async {
      final c = make(_Answers({'192.168.1.20'}, slow: {'100.100.1.20': const Duration(seconds: 3)}));
      final clock = Stopwatch()..start();
      final conn = await c.read(connectionProvider.notifier).look();
      expect(conn.address, 'http://192.168.1.20:2283');
      expect(clock.elapsed, lessThan(const Duration(seconds: 1)));
    });

    test('list order still wins over speed', () async {
      final c = make(_Answers({'192.168.1.20', '100.100.1.20'}, slow: {'192.168.1.20': const Duration(milliseconds: 300)}));
      expect((await c.read(connectionProvider.notifier).look()).address, 'http://192.168.1.20:2283');
    });

    test('an address changed during a look is looked at too', () async {
      final c = make(_Answers({'10.9.9.9'}));
      final going = c.read(connectionProvider.notifier).look();
      c.read(settingsProvider.notifier).update((s) => s.copyWith(addresses: const [ServerAddress('http://10.9.9.9:2283')]));
      await c.read(connectionProvider.notifier).look();
      await going;
      // Whichever finishes last, the new address is the one in use.
      await Future<void>.delayed(Duration.zero);
      expect(c.read(connectionProvider).address, 'http://10.9.9.9:2283');
    });

    test('the first address in the list that answers is used', () async {
      final c = make(_Answers({'100.100.1.20'}));
      var conn = await c.read(connectionProvider.notifier).look();
      expect(conn.address, 'http://100.100.1.20:2283', reason: 'only the second address answers');
      final c2 = make(_Answers({'192.168.1.20', '100.100.1.20'}));
      conn = await c2.read(connectionProvider.notifier).look();
      expect(conn.address, 'http://192.168.1.20:2283');
      final c3 = make(_Answers({}));
      conn = await c3.read(connectionProvider.notifier).look();
      expect(conn.connected, isFalse);
    });

    test("a Pi out of reach isn't looked for again by every picture", () async {
      final server = _Answers({});
      final c = make(server);
      expect((await c.read(connectionProvider.notifier).look()).connected, isFalse);
      final once = server.checks;
      final addresses = await Future.wait([for (var i = 0; i < 20; i++) c.read(connectionProvider.notifier).address()]);
      expect(addresses, everyElement(isNull));
      expect(server.checks, once, reason: 'no new look within ${ConnectionNotifier.missedFor.inSeconds} s');
      // A network change or an edited address still looks at once.
      await c.read(connectionProvider.notifier).look();
      expect(server.checks, once * 2);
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
  _Answers(this.up, {this.slow = const {}});
  final Set<String> up;
  final Map<String, Duration> slow;
  var ended = false;
  var checks = 0;

  @override
  Future<ServerCheck> check(String address) async {
    checks++;
    final host = Uri.parse(normalizeAddress(address)).host;
    if (slow[host] case final d?) await Future<void>.delayed(d);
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

class _Wifi implements WifiReader {
  const _Wifi(this.network);
  final WifiNetwork? network;
  @override
  Future<WifiNetwork?> now() async => network;
}

/// The address rules have their own tests; these talk to test servers.
Future<String?> allowAll(Uri _) async => null;
