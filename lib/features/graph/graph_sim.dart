import 'dart:math';
import 'dart:ui';

import '../../data/graph_models.dart';

/// One dot in the simulation: a photo, or a cluster.
class SimNode {
  SimNode({required this.id, required this.position, this.photoId, this.clusterId, this.hub = false});

  final String id;
  final String? photoId;
  final String? clusterId;
  final bool hub;
  Offset position;
  Offset velocity = Offset.zero;

  /// Held by a finger: the simulation doesn't move it.
  bool pinned = false;
  int degree = 0;

  /// Size in world units. Clusters grow with their photos, photos with how
  /// many links they have, like Obsidian sizes notes by their links.
  double radius = 4;
}

/// A force-directed layout in the style of d3-force (what Obsidian's graph
/// uses): every node pushes the others away, links pull their ends toward a
/// set length, and a weak pull keeps everything near the middle. "Heat"
/// ([alpha]) cools each step until the graph settles; dragging a node
/// warms it up again so its neighbors follow.
class GraphSim {
  GraphSim(PhotoGraph graph) {
    for (final c in graph.clusters) {
      _add(SimNode(id: PhotoGraph.hubId(c.id), position: c.hub, clusterId: c.id, hub: true));
    }
    for (final n in graph.nodes) {
      _add(SimNode(id: n.photoId, photoId: n.photoId, clusterId: n.clusterId, position: n.position));
    }
    for (final l in graph.links) {
      final a = index[l.a], b = index[l.b];
      if (a == null || b == null || a == b) continue;
      links.add((a, b));
      nodes[a].degree++;
      nodes[b].degree++;
    }
    final sizes = {for (final c in graph.clusters) c.id: c.size};
    for (final n in nodes) {
      n.radius = n.hub ? 7 + 1.6 * sqrt(sizes[n.clusterId] ?? 1) : 3.2 + 0.6 * min(n.degree, 6);
    }
  }

  final nodes = <SimNode>[];
  final links = <(int, int)>[];
  final index = <String, int>{};

  void _add(SimNode n) {
    index[n.id] = nodes.length;
    nodes.add(n);
  }

  double alpha = 1;
  double alphaTarget = 0;
  static const _alphaMin = 0.004;
  static const _alphaDecay = 0.02;
  static const _velocityDecay = 0.45;

  bool get settled => alpha < _alphaMin && alphaTarget == 0;

  /// Keep the graph moving while a node is dragged.
  void heat() {
    alphaTarget = 0.3;
    if (alpha < 0.3) alpha = 0.3;
  }

  void cool() => alphaTarget = 0;

  void step() {
    alpha += (alphaTarget - alpha) * _alphaDecay;
    final n = nodes.length;

    // Links: pull toward a resting length (longer from a cluster's node).
    for (final (i, j) in links) {
      final a = nodes[i], b = nodes[j];
      final d = (b.position + b.velocity) - (a.position + a.velocity);
      final dist = max(d.distance, 0.01);
      final rest = (a.hub || b.hub) ? 22.0 : 34.0;
      // Weaker for busy nodes, so hubs don't collapse into a ball.
      final strength = 1 / min(a.degree, b.degree).clamp(1, 99);
      final pull = d * ((dist - rest) / dist * alpha * strength * 0.9);
      final wb = a.degree / (a.degree + b.degree);
      if (!b.pinned) b.velocity -= pull * wb;
      if (!a.pinned) a.velocity += pull * (1 - wb);
    }

    // Every pair pushes apart (fine for hundreds of nodes; the Pi's layout
    // carries the weight for big libraries).
    for (var i = 0; i < n; i++) {
      final a = nodes[i];
      for (var j = i + 1; j < n; j++) {
        final b = nodes[j];
        var d = b.position - a.position;
        var d2 = d.distanceSquared;
        if (d2 == 0) {
          d = Offset(0.01 * (i - j), 0.01);
          d2 = d.distanceSquared;
        }
        if (d2 > 160000) continue; // too far to matter
        d2 = max(d2, 16);
        // Clusters push each other apart hard, so groups stay separate,
        // but a cluster's own node sits in the middle of its photos.
        final charge = (a.hub && b.hub) ? 5.0 : 1.0;
        final push = d * (-90 * charge * alpha / d2);
        if (!a.pinned) a.velocity += push;
        if (!b.pinned) b.velocity -= push;
      }
    }

    // Gentle pull to the middle, so loose photos don't drift off.
    for (final a in nodes) {
      if (a.pinned) {
        a.velocity = Offset.zero;
        continue;
      }
      a.velocity -= a.position * (0.012 * alpha);
      a.velocity *= 1 - _velocityDecay;
      a.position += a.velocity;
    }
  }

  /// Run the first, wild part of the settling up front so the graph opens
  /// nearly in place and only drifts the last bit on screen.
  void warmUp([int steps = 220]) {
    for (var i = 0; i < steps && alpha > 0.06; i++) {
      step();
    }
  }

  Rect bounds() {
    var r = Rect.fromCircle(center: nodes.first.position, radius: nodes.first.radius);
    for (final n in nodes) {
      r = r.expandToInclude(Rect.fromCircle(center: n.position, radius: n.radius));
    }
    return r;
  }

  /// The node under [world], if any. [slop] widens small targets for
  /// fingers.
  SimNode? hit(Offset world, double slop) {
    SimNode? best;
    var bestD = double.infinity;
    for (final n in nodes) {
      final d = (n.position - world).distance;
      if (d <= max(n.radius, slop) && d < bestD) {
        best = n;
        bestD = d;
      }
    }
    return best;
  }

  /// Node indices linked to [i].
  /// What lights up when node [i] is tapped. A small group lights every
  /// link; a big one (more than [limit]) only the [limit] nearest, and the
  /// rest of the group gets a faint tint, so it never turns into a blob.
  ({Set<int> lit, Set<int> tinted}) focus(int i, {int limit = litLimit}) {
    final near = {
      ...neighbors(i),
      for (var k = 0; k < nodes.length; k++)
        if (k != i && nodes[i].hub && nodes[k].clusterId == nodes[i].clusterId) k,
    }.toList();
    if (near.length <= limit) return (lit: near.toSet(), tinted: const {});
    final p = nodes[i].position;
    near.sort((a, b) => (nodes[a].position - p).distanceSquared.compareTo((nodes[b].position - p).distanceSquared));
    return (lit: near.take(limit).toSet(), tinted: near.skip(limit).toSet());
  }

  static const litLimit = 30;

  Set<int> neighbors(int i) => {
        for (final (a, b) in links)
          if (a == i) b else if (b == i) a,
      };
}
