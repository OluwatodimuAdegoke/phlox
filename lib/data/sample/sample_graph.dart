import 'dart:math';
import 'dart:ui';

import '../graph_models.dart';
import '../models.dart';

/// Phase 1 only: a hand-made graph of the sample photos, grouped by what's
/// in them (looked at by eye, standing in for CLIP). The layout here is a
/// simple stand-in for the helper's real layout. Removed in phase 2.
class SampleGraph implements GraphSource {
  static const _clusters = {
    'desk': ['p0.jpg', 'p8.jpg', 'p48.jpg', 'p24.jpg', 'p252.jpg', 'p373.jpg'],
    'the sea': ['p16.jpg', 'p269.jpg', 'p295.jpg', 'p381.jpg', 'p356.jpg', 'p131.jpg', 'p313.jpg'],
    'fields': ['p72.jpg', 'p89.jpg', 'p98.jpg', 'p107.jpg', 'p64.jpg', 'p277.jpg', 'p174.jpg'],
    'hills & trails': ['p166.jpg', 'p198.jpg', 'p287.jpg', 'p216.jpg', 'p190.jpg', 'p339.jpg', 'p260.jpg', 'p140.jpg', 'p182.jpg'],
    'city': ['p234.jpg', 'p242.jpg', 'p348.jpg', 'p398.jpg', 'p158.jpg'],
    'home': ['p225.jpg', 'p365.jpg', 'p305.jpg', 'p208.jpg', 'p389.jpg'],
    'textures': ['p115.jpg', 'p123.jpg', 'p80.jpg', 'p40.jpg', 'p329.jpg', 'p32.jpg'],
  };

  static const world = Size(800, 1000);

  /// Photos in a cluster are kept at least this far apart, so their
  /// thumbnails don't overlap when zoomed in.
  static const minGap = 26.0;

  @override
  Future<PhotoGraph> load(List<Photo> photos) async {
    final byId = {for (final p in photos) p.id: p};
    final rng = Random(11);

    final specs = [
      for (final e in _clusters.entries)
        (e.key, e.value.map((f) => byId[f]).whereType<Photo>().toList()..sort((a, b) => a.takenAt.compareTo(b.takenAt))),
    ].where((s) => s.$2.isNotEmpty).toList();
    DateTime middle(List<Photo> ps) => ps[ps.length ~/ 2].takenAt;
    specs.sort((a, b) => middle(a.$2).compareTo(middle(b.$2)));

    final clusters = <GraphCluster>[];
    final nodes = <GraphNode>[];
    final edges = <GraphEdge>[];
    final k = specs.length;

    for (var i = 0; i < k; i++) {
      final (label, ps) = specs[i];
      // Oldest cluster at the top, newest at the bottom, zig-zagging.
      final t = k == 1 ? 0.5 : i / (k - 1);
      final hub = Offset((i.isEven ? 220.0 : 500.0) + rng.nextDouble() * 80, 130 + t * 740);
      final radius = 50 + 9 * sqrt(ps.length);
      final pos = [
        for (var j = 0; j < ps.length; j++)
          () {
            final a = 2 * pi * j / ps.length + rng.nextDouble() * 0.6;
            final d = radius * (0.55 + 0.45 * rng.nextDouble());
            return hub + Offset(cos(a) * d, sin(a) * d);
          }(),
      ];
      _spread(pos, hub);

      for (var j = 0; j < ps.length; j++) {
        nodes.add(GraphNode(photoId: ps[j].id, position: pos[j], clusterId: label));
        edges.add(GraphEdge(hub, pos[j]));
      }
      // Link each photo to its nearest neighbor, like similar photos.
      final linked = <(int, int)>{};
      for (var j = 0; j < pos.length; j++) {
        var best = -1;
        for (var q = 0; q < pos.length; q++) {
          if (q != j && (best < 0 || (pos[q] - pos[j]).distance < (pos[best] - pos[j]).distance)) best = q;
        }
        if (best >= 0 && linked.add((min(j, best), max(j, best)))) edges.add(GraphEdge(pos[j], pos[best]));
      }

      clusters.add(GraphCluster(
        id: label,
        label: label,
        photoIds: [for (final p in ps) p.id],
        hub: hub,
        start: ps.first.takenAt,
        end: ps.last.takenAt,
      ));
    }

    // Photos in no cluster float on their own, away from the clusters.
    final clustered = {for (final n in nodes) n.photoId};
    for (final p in photos.where((p) => !clustered.contains(p.id))) {
      var best = const Offset(40, 40);
      var bestDist = -1.0;
      for (var tries = 0; tries < 60; tries++) {
        final c = Offset(40 + rng.nextDouble() * (world.width - 80), 40 + rng.nextDouble() * (world.height - 80));
        final d = [...clusters.map((x) => x.hub), ...nodes.map((n) => n.position)].map((h) => (h - c).distance).reduce(min);
        if (d > bestDist) {
          bestDist = d;
          best = c;
        }
        if (d > 160) break;
      }
      nodes.add(GraphNode(photoId: p.id, position: best));
    }

    return PhotoGraph(size: world, clusters: clusters, nodes: nodes, edges: edges);
  }

  /// Push points apart until none are closer than [minGap], keeping them
  /// off the hub too.
  static void _spread(List<Offset> pos, Offset hub) {
    for (var iter = 0; iter < 60; iter++) {
      var moved = false;
      for (var a = 0; a < pos.length; a++) {
        for (var b = a + 1; b < pos.length; b++) {
          final d = pos[b] - pos[a];
          final dist = d.distance;
          if (dist < minGap) {
            final dir = dist == 0 ? const Offset(1, 0) : d / dist;
            final push = dir * ((minGap - dist) / 2 + 0.5);
            pos[a] -= push;
            pos[b] += push;
            moved = true;
          }
        }
        final h = pos[a] - hub;
        if (h.distance < minGap * 1.2) {
          pos[a] = hub + (h.distance == 0 ? const Offset(1, 0) : h / h.distance) * minGap * 1.2;
          moved = true;
        }
      }
      if (!moved) break;
    }
  }
}
