import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:phlox/data/graph_models.dart';
import 'package:phlox/data/immich/session_store.dart';
import 'package:phlox/data/library/helper_graph.dart';
import 'package:phlox/data/models.dart';

Photo photo(String id) => Photo(id: id, image: const AssetImage('x'), width: 1, height: 1, takenAt: DateTime(2026, 12, 1));

final doc = {
  'version': 'v1',
  'clusters': [
    {'id': 'c0', 'label': 'austin', 'photos': ['a', 'b', 'gone'], 'hub': {'x': 10, 'y': 20}, 'start': '2026-01-01T00:00:00', 'end': '2026-02-01T00:00:00'},
    {'id': 'c1', 'label': 'only gone', 'photos': ['gone'], 'hub': {'x': 0, 'y': 0}, 'start': '2026-01-01T00:00:00', 'end': '2026-01-01T00:00:00'},
  ],
  'nodes': [
    {'id': 'a', 'x': 1, 'y': 2, 'cluster': 'c0'},
    {'id': 'b', 'x': 3, 'y': 4, 'cluster': 'c0'},
    {'id': 'gone', 'x': 5, 'y': 6, 'cluster': 'c0'},
  ],
  'links': [
    {'a': 'a', 'b': 'b', 'w': 0.9},
    {'a': 'a', 'b': 'gone', 'w': 0.8},
  ],
};

void main() {
  test("the helper's graph becomes the app's, with only the photos Phlox shows", () {
    final g = HelperGraph.fromJson(doc, [photo('a'), photo('b'), photo('new')]);
    expect(g.clusters.map((c) => c.id), ['c0']);
    expect(g.clusters.single.photoIds, ['a', 'b']);
    expect(g.clusters.single.hub, const Offset(10, 20));
    expect(g.nodes.map((n) => n.photoId).toSet(), {'a', 'b', 'new'});
    expect(g.nodes.firstWhere((n) => n.photoId == 'new').clusterId, isNull);
    final pairs = g.links.map((l) => '${l.a}-${l.b}').toSet();
    expect(pairs, {'${PhotoGraph.hubId('c0')}-a', '${PhotoGraph.hubId('c0')}-b', 'a-b'});
  });

  test('the graph is kept on the phone and fetched again only when it changed', () async {
    final dir = await Directory.systemTemp.createTemp('graph');
    final file = File('${dir.path}/graph.json');
    final store = MemorySessionStore();
    await store.write(const Session(token: 't', email: 'me@x'));
    var calls = 0;
    var up = true;
    String? sentTag;
    final client = MockClient((req) async {
      calls++;
      if (!up) throw const SocketException('down');
      expect(req.url.toString(), 'http://192.168.1.20:2290/api/graph');
      expect(req.headers['authorization'], 'Bearer t');
      sentTag = req.headers['if-none-match'];
      if (sentTag == '"v1"') return http.Response('', 304);
      return http.Response(jsonEncode(doc), 200);
    });
    HelperGraph source() => HelperGraph(allowed: allowAll, sessions: store, address: () async => 'http://192.168.1.20:2283', cacheFile: () async => file, client: client, wait: Duration.zero);

    final photos = [photo('a'), photo('b')];
    expect((await source().load(photos)).clusters.single.label, 'austin');
    expect(await file.exists(), isTrue);
    await source().load(photos);
    expect(sentTag, '"v1"');
    up = false;
    expect((await source().load(photos)).clusters.single.label, 'austin', reason: 'the kept graph, while the helper is down');
    expect(calls, 3);
    await file.delete();
    expect(() => source().load(photos), throwsA(isA<GraphProblem>()));
    await dir.delete(recursive: true);
  });

  test('a first build on the Pi is waited for', () async {
    final dir = await Directory.systemTemp.createTemp('graph');
    final store = MemorySessionStore();
    await store.write(const Session(token: 't', email: 'me@x'));
    var n = 0;
    final client = MockClient((req) async => ++n < 3 ? http.Response('{"status":"building"}', 202) : http.Response(jsonEncode(doc), 200));
    final g = await HelperGraph(allowed: allowAll, sessions: store, address: () async => '192.168.1.20:2283', cacheFile: () async => File('${dir.path}/g.json'), client: client, wait: Duration.zero).load([photo('a')]);
    expect(g.nodes.single.photoId, 'a');
    await dir.delete(recursive: true);
  });

  test('status and rebuild go to the helper with the login', () async {
    final store = MemorySessionStore();
    await store.write(const Session(token: 't', email: 'me@x'));
    final seen = <String>[];
    final client = MockClient((req) async {
      seen.add('${req.method} ${req.url.path} ${req.headers['authorization']}');
      if (req.url.path == '/api/status') {
        return http.Response(jsonEncode({'version': '0.1.0', 'database': true, 'schema': true, 'problem': null, 'building': false, 'lastError': null, 'graph': {'builtAt': 1797651284.3, 'seconds': 0.1, 'photos': 14, 'clusters': 2, 'links': 26}}), 200);
      }
      return http.Response('{"status":"building"}', 202);
    });
    final h = HelperGraph(allowed: allowAll, sessions: store, address: () async => 'http://192.168.1.20:2283', cacheFile: () async => File('x'), client: client);
    final s = await h.status();
    expect(s.ok, isTrue);
    expect((s.photos, s.clusters, s.links), (14, 2, 26));
    await h.rebuild();
    expect(seen, ['GET /api/status Bearer t', 'POST /api/graph/rebuild Bearer t']);
  });

  test('the helper port comes from Settings, at the address Immich uses now', () {
    var port = 2290;
    final h = HelperGraph(allowed: allowAll, sessions: MemorySessionStore(), address: () async => null, cacheFile: () async => File('x'), port: () => port);
    expect(h.helperUri('http://photos:2283', '/api/graph').toString(), 'http://photos:2290/api/graph');
    port = 3000;
    expect(h.helperUri('100.100.1.20:2283', '/api/graph').toString(), 'http://100.100.1.20:3000/api/graph');
  });

  test('renaming: sent to the helper; a renamed graph keeps its layout', () async {
    final store = MemorySessionStore();
    await store.write(const Session(token: 't', email: 'me@x'));
    Map<String, Object?>? sent;
    final client = MockClient((req) async {
      sent = (jsonDecode(req.body) as Map).cast();
      return http.Response('{"version":"v2"}', 200);
    });
    final h = HelperGraph(allowed: allowAll, sessions: store, address: () async => 'http://192.168.1.20:2283', cacheFile: () async => File('x'), client: client);
    final before = HelperGraph.fromJson(doc, [photo('a'), photo('b')]);
    await h.rename(before.clusters.first, ' lake trip ');
    expect(sent, {'photos': ['a', 'b'], 'name': 'lake trip'});

    final renamed = jsonDecode(jsonEncode(doc)) as Map<String, Object?>;
    final c0 = (renamed['clusters'] as List).first as Map;
    c0['autoLabel'] = c0['label'];
    c0['label'] = 'lake trip';
    c0['named'] = true;
    final after = HelperGraph.fromJson(renamed, [photo('a'), photo('b')]);
    expect(after.clusters.first.label, 'lake trip');
    expect(after.clusters.first.autoLabel, 'austin');
    expect(before.clusters.first.autoLabel, isNull);
    expect(after.sameShape(before), isTrue);
    expect(HelperGraph.fromJson(doc, [photo('a')]).sameShape(before), isFalse);
  });

  test('icons and removing go to the helper; a removed cluster is left out, its photos stay', () async {
    final store = MemorySessionStore();
    await store.write(const Session(token: 't', email: 'me@x'));
    final sent = <String, Object?>{};
    final client = MockClient((req) async {
      sent[req.url.path] = jsonDecode(req.body);
      return http.Response('{"version":"v2"}', 200);
    });
    final h = HelperGraph(allowed: allowAll, sessions: store, address: () async => 'http://192.168.1.20:2283', cacheFile: () async => File('x'), client: client);
    final c = HelperGraph.fromJson(doc, [photo('a'), photo('b')]).clusters.first;
    await h.setIcon(c, 'ti:sun');
    await h.remove(c);
    await h.remove(c, removed: false);
    expect(sent['/api/clusters/icon'], {'photos': ['a', 'b'], 'icon': 'ti:sun'});
    expect(sent['/api/clusters/remove'], {'photos': ['a', 'b'], 'removed': false});

    final changed = jsonDecode(jsonEncode(doc)) as Map<String, Object?>;
    final c0 = (changed['clusters'] as List).first as Map;
    c0['word'] = 'beach';
    c0['icon'] = 'photo:a';
    final g = HelperGraph.fromJson(changed, [photo('a'), photo('b')]);
    expect((g.clusters.first.word, g.clusters.first.icon), ('beach', 'photo:a'));
    c0['removed'] = true;
    final gone = HelperGraph.fromJson(changed, [photo('a'), photo('b')]);
    expect(gone.clusters, isEmpty);
    expect(gone.nodes.map((n) => (n.photoId, n.clusterId)), [('a', null), ('b', null)]);
    expect(gone.links.map((l) => '${l.a}-${l.b}'), ['a-b']);
  });

  test("with a graph on the phone it opens at once; the helper's newer one follows", () async {
    final dir = await Directory.systemTemp.createTemp('graph');
    final file = File('${dir.path}/graph.json');
    await file.writeAsString(jsonEncode(doc));
    final store = MemorySessionStore();
    await store.write(const Session(token: 't', email: 'me@x'));
    final newer = jsonDecode(jsonEncode(doc)) as Map<String, Object?>;
    newer['version'] = 'v2';
    ((newer['clusters'] as List).first as Map)['label'] = 'lisbon';
    final slow = Completer<void>();
    final client = MockClient((req) async {
      await slow.future;
      return http.Response(jsonEncode(newer), 200);
    });
    final h = HelperGraph(allowed: allowAll, sessions: store, address: () async => 'http://192.168.1.20:2283', cacheFile: () async => file, client: client, quickWait: const Duration(milliseconds: 20));
    final updated = h.updated.first;
    expect((await h.load([photo('a'), photo('b')])).clusters.single.label, 'austin', reason: 'the kept one, without waiting');
    slow.complete();
    await updated;
    expect((jsonDecode(await file.readAsString()) as Map)['version'], 'v2');
    await dir.delete(recursive: true);
  });
}

/// The address rules have their own tests; these talk to test servers.
Future<String?> allowAll(Uri _) async => null;
