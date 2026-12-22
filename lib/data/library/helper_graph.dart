import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:http/http.dart' as http;

import '../graph_models.dart';
import '../immich/immich_server.dart' show defaultAllowed;
import '../immich/net_rules.dart';
import '../immich/session_store.dart';
import '../models.dart';

/// Something to tell the person instead of drawing the graph.
class GraphProblem implements Exception {
  const GraphProblem(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The graph from the Phlox helper on the Pi (its own repo:
/// phlox-helper). Same host as Immich, port [port]. The last graph is
/// kept on the phone, so it opens at once and works when the helper
/// can't be reached; the helper only sends it again when it changed.
class HelperGraph implements GraphSource {
  HelperGraph({required this.sessions, required this.address, required this.cacheFile, http.Client? client, int Function()? port, this.allowed = defaultAllowed, this.wait = const Duration(seconds: 10), this.quickWait = const Duration(seconds: 2)})
      : _client = client ?? http.Client(),
        port = port ?? (() => defaultPort);

  static const defaultPort = 2290;

  final SessionStore sessions;

  /// Immich's address now, or null when the Pi can't be reached.
  final Future<String?> Function() address;
  final Future<File> Function() cacheFile;
  /// From Settings; read each time, so a change applies at once.
  final int Function() port;
  final Future<String?> Function(Uri uri) allowed;
  final Duration wait;

  /// How long to wait for the helper before showing the graph kept on
  /// the phone.
  final Duration quickWait;
  final http.Client _client;

  /// Every request to the helper goes through here. Redirects aren't
  /// followed: one could carry the login to an address the private-address
  /// rule never saw (the same rule as the Immich requests).
  Future<http.Response> _call(String method, Uri uri, {Map<String, String> headers = const {}, String? body, required Duration timeout}) async {
    final req = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll(headers);
    if (body != null) req.body = body;
    final streamed = await _client.send(req).timeout(timeout);
    // A graph of a big library is a few MB; nothing near this.
    return readCapped(streamed, maxBytes: 200 * 1000 * 1000).timeout(timeout);
  }

  /// The helper's address next to an Immich address.
  Uri helperUri(String immich, String path) {
    final u = Uri.parse(normalizeAddress(immich));
    return u.replace(port: port(), path: path);
  }

  /// Whether the helper answers; null when the Pi itself can't be reached.
  Future<bool?> running() async {
    final at = await address();
    if (at == null) return null;
    try {
      final uri = helperUri(at, '/api/health');
      if (await allowed(uri) != null) return false;
      final r = await _call('GET', uri, timeout: const Duration(seconds: 4));
      return r.statusCode == 200 && (jsonDecode(r.body) as Map)['ok'] == true;
    } on Object {
      return false;
    }
  }

  Future<(Uri, Map<String, String>)> _authed(String path) async {
    final at = await address();
    if (at == null) throw const GraphProblem("can't reach your server");
    final s = await sessions.read();
    if (s == null) throw const GraphProblem('sign in again');
    final uri = helperUri(at, path);
    if (await allowed(uri) != null) throw const GraphProblem('address not allowed');
    return (uri, {'authorization': 'Bearer ${s.token}', 'accept': 'application/json'});
  }

  /// How the helper and your graph are doing.
  Future<HelperStatus> status() async {
    final (uri, headers) = await _authed('/api/status');
    final http.Response r;
    try {
      r = await _call('GET', uri, headers: headers, timeout: const Duration(seconds: 8));
    } on Object {
      throw const GraphProblem("the graph helper isn't answering. is it set up on your server?");
    }
    if (r.statusCode == 401) throw const GraphProblem('sign in again');
    if (r.statusCode != 200) throw GraphProblem('the graph helper said ${r.statusCode}');
    return HelperStatus.fromJson((jsonDecode(r.body) as Map).cast());
  }

  /// Asks the helper to rebuild your graph now.
  Future<void> rebuild() async {
    final (uri, headers) = await _authed('/api/graph/rebuild');
    final http.Response r;
    try {
      r = await _call('POST', uri, headers: headers, timeout: const Duration(seconds: 8));
    } on Object {
      throw const GraphProblem("the graph helper isn't answering");
    }
    if (r.statusCode == 401) throw const GraphProblem('sign in again');
    if (r.statusCode >= 300) throw GraphProblem('the graph helper said ${r.statusCode}');
  }

  /// Asks for a rebuild and waits until it's done (usually under a second;
  /// the first after a helper update can take ~15 s, so up to 90 s).
  /// Throws if it's still going after that, instead of saying it's done.
  Future<void> rebuildAndWait({Duration every = const Duration(seconds: 2), int tries = 45}) async {
    await rebuild();
    for (var i = 0; i < tries; i++) {
      await Future<void>.delayed(every);
      if (!(await status()).building) return;
    }
    throw const GraphProblem('still building. the graph updates by itself when it\'s done');
  }

  /// Drops the graph kept on the phone (signing out, another account).
  Future<void> forget() async {
    final f = await cacheFile();
    if (await f.exists()) await f.delete();
  }

  @override
  Future<void> rename(GraphCluster cluster, String name) =>
      _change('/api/clusters/name', {'photos': cluster.photoIds, 'name': name.trim()}, 'rename clusters');

  @override
  Future<void> setIcon(GraphCluster cluster, String icon) =>
      _change('/api/clusters/icon', {'photos': cluster.photoIds, 'icon': icon}, 'change icons');

  @override
  Future<void> remove(GraphCluster cluster, {bool removed = true}) =>
      _change('/api/clusters/remove', {'photos': cluster.photoIds, 'removed': removed}, 'remove clusters');

  /// Sends a change to a cluster. [what] finishes "update the graph helper
  /// on your server to …" for a helper too old to know it.
  Future<void> _change(String path, Map<String, Object> body, String what) async {
    final (uri, headers) = await _authed(path);
    final http.Response r;
    try {
      r = await _call('POST', uri, headers: {...headers, 'content-type': 'application/json'}, body: jsonEncode(body), timeout: const Duration(seconds: 10));
    } on Object {
      throw const GraphProblem("the graph helper isn't answering");
    }
    if (r.statusCode == 401) throw const GraphProblem('sign in again');
    if (r.statusCode == 404) throw GraphProblem('update the graph helper on your server to $what');
    if (r.statusCode >= 300) throw GraphProblem('the graph helper said ${r.statusCode}');
  }

  final _updated = StreamController<void>.broadcast();

  @override
  Stream<void> get updated => _updated.stream;

  @override
  Future<PhotoGraph> load(List<Photo> photos) async {
    final file = await cacheFile();
    Map<String, Object?>? cached;
    try {
      if (await file.exists()) cached = (jsonDecode(await file.readAsString()) as Map).cast();
    } on Object {
      cached = null;
    }
    final version = cached?['version'] as String?;
    Future<void> keep(Map<String, Object?> fresh) async {
      if (fresh['version'] != version) await file.writeAsString(jsonEncode(fresh));
    }

    if (cached == null) {
      final fresh = await _fetch(null);
      if (fresh == null) throw const GraphProblem("can't reach the graph helper");
      await keep(fresh);
      return fromJson(fresh, photos);
    }
    // With a graph kept on the phone, it opens at once: if the helper
    // doesn't answer quickly, show the kept one and swap in the new one
    // when it comes ([updated]).
    final asking = _fetch(version).then<Map<String, Object?>?>((f) => f, onError: (Object _) => null);
    final quick = await Future.any([
      asking.then((f) => (done: true, fresh: f)),
      Future.delayed(quickWait, () => (done: false, fresh: null as Map<String, Object?>?)),
    ]);
    if (quick.done) {
      final fresh = quick.fresh;
      if (fresh != null) await keep(fresh);
      return fromJson(fresh ?? cached, photos);
    }
    unawaited(asking.then((fresh) async {
      if (fresh == null || fresh['version'] == version) return;
      await keep(fresh);
      _updated.add(null);
    }));
    return fromJson(cached, photos);
  }

  /// The new graph, or null when the one kept is still current.
  Future<Map<String, Object?>?> _fetch(String? version) async {
    final at = await address();
    if (at == null) throw const GraphProblem("can't reach your server");
    final s = await sessions.read();
    if (s == null) throw const GraphProblem('sign in again');
    final uri = helperUri(at, '/api/graph');
    if (await allowed(uri) != null) throw const GraphProblem('address not allowed');
    for (var attempt = 0; attempt < 12; attempt++) {
      final http.Response r;
      try {
        r = await _call('GET', uri, headers: {
          'authorization': 'Bearer ${s.token}',
          'accept': 'application/json',
          if (version != null) 'if-none-match': '"$version"',
        }, timeout: const Duration(seconds: 30));
      } on Object {
        throw const GraphProblem("the graph helper isn't answering. is it set up on your server?");
      }
      switch (r.statusCode) {
        case 200:
          return (jsonDecode(r.body) as Map).cast();
        case 304:
          return null;
        case 202:
          // First build on the Pi: wait for it.
          await Future<void>.delayed(wait);
        case 401:
          throw const GraphProblem('sign in again');
        default:
          throw GraphProblem('the graph helper said ${r.statusCode}');
      }
    }
    throw const GraphProblem('your server is still building your graph. try again in a minute');
  }

  /// The helper's JSON as a graph of the photos Phlox shows. Photos it
  /// doesn't know yet (no fingerprint, or not backed up) float on their own.
  static PhotoGraph fromJson(Map<String, Object?> j, List<Photo> photos, {int seed = 11}) {
    final shown = {for (final p in photos) p.id};
    final rng = Random(seed);
    final clusters = <GraphCluster>[];
    final nodes = <GraphNode>[];
    final links = <GraphLink>[];
    final placed = <String>{};

    for (final c in (j['clusters'] as List? ?? const []).cast<Map>()) {
      // Removed: its photos float on their own.
      if (c['removed'] == true) continue;
      final ids = [for (final id in (c['photos'] as List? ?? const [])) if (id is String && shown.contains(id)) id];
      if (ids.isEmpty) continue;
      final hub = c['hub'] is Map ? Offset(((c['hub'] as Map)['x'] as num).toDouble(), ((c['hub'] as Map)['y'] as num).toDouble()) : Offset.zero;
      final id = c['id'] as String;
      clusters.add(GraphCluster(
        id: id,
        label: (c['label'] as String?) ?? '',
        autoLabel: c['named'] == true ? c['autoLabel'] as String? : null,
        word: c['word'] as String?,
        icon: c['icon'] as String?,
        photoIds: ids,
        hub: hub,
        start: DateTime.tryParse(c['start'] as String? ?? '') ?? DateTime(1970),
        end: DateTime.tryParse(c['end'] as String? ?? '') ?? DateTime(1970),
      ));
      for (final p in ids) {
        links.add(GraphLink(PhotoGraph.hubId(id), p));
      }
    }
    final clusterIds = {for (final c in clusters) c.id};
    var spread = 300.0;
    for (final n in (j['nodes'] as List? ?? const []).cast<Map>()) {
      final id = n['id'];
      if (id is! String || !shown.contains(id) || !placed.add(id)) continue;
      final pos = Offset((n['x'] as num).toDouble(), (n['y'] as num).toDouble());
      spread = max(spread, pos.distance);
      final c = n['cluster'];
      nodes.add(GraphNode(photoId: id, position: pos, clusterId: c is String && clusterIds.contains(c) ? c : null));
    }
    for (final l in (j['links'] as List? ?? const []).cast<Map>()) {
      final a = l['a'], b = l['b'];
      if (a is String && b is String && placed.contains(a) && placed.contains(b)) links.add(GraphLink(a, b));
    }
    for (final p in photos) {
      if (placed.contains(p.id)) continue;
      final a = rng.nextDouble() * 2 * pi;
      nodes.add(GraphNode(photoId: p.id, position: Offset(cos(a), sin(a)) * (spread + 60 + rng.nextDouble() * 80)));
    }
    return PhotoGraph(clusters: clusters, nodes: nodes, links: links);
  }
}

/// What the helper's /api/status says.
class HelperStatus {
  const HelperStatus({required this.version, required this.ok, this.problem, this.building = false, this.lastError, this.builtAt, this.seconds, this.photos, this.clusters, this.links});

  factory HelperStatus.fromJson(Map<String, Object?> j) {
    final g = j['graph'] is Map ? (j['graph'] as Map).cast<String, Object?>() : null;
    return HelperStatus(
      version: (j['version'] as String?) ?? '?',
      ok: j['schema'] == true,
      problem: j['problem'] as String?,
      building: j['building'] == true,
      lastError: j['lastError'] as String?,
      builtAt: g?['builtAt'] is num ? DateTime.fromMillisecondsSinceEpoch(((g!['builtAt'] as num) * 1000).round()) : null,
      seconds: (g?['seconds'] as num?)?.toDouble(),
      photos: (g?['photos'] as num?)?.toInt(),
      clusters: (g?['clusters'] as num?)?.toInt(),
      links: (g?['links'] as num?)?.toInt(),
    );
  }

  final String version;

  /// Can read Immich's database, and it looks as expected.
  final bool ok;
  final String? problem;
  final bool building;
  final String? lastError;
  final DateTime? builtAt;
  final double? seconds;
  final int? photos;
  final int? clusters;
  final int? links;
}
