import 'dart:math';
import 'dart:ui';

import '../graph_models.dart';
import '../models.dart';

/// For tests and previews: a hand-made graph of the sample photos, grouped by what's
/// in them (looked at by eye, standing in for CLIP). Links stand in for
/// "these two photos are similar".
class SampleGraph implements GraphSource {
  static const groups = {
    'desk': ['p0.jpg', 'p8.jpg', 'p48.jpg', 'p24.jpg', 'p252.jpg', 'p373.jpg'],
    'the sea': ['p16.jpg', 'p269.jpg', 'p295.jpg', 'p381.jpg', 'p356.jpg', 'p131.jpg', 'p313.jpg'],
    'fields': ['p72.jpg', 'p89.jpg', 'p98.jpg', 'p107.jpg', 'p64.jpg', 'p277.jpg', 'p174.jpg'],
    'hills & trails': ['p166.jpg', 'p198.jpg', 'p287.jpg', 'p216.jpg', 'p190.jpg', 'p339.jpg', 'p260.jpg', 'p140.jpg', 'p182.jpg'],
    'city': ['p234.jpg', 'p242.jpg', 'p348.jpg', 'p398.jpg', 'p158.jpg'],
    'home': ['p225.jpg', 'p365.jpg', 'p305.jpg', 'p208.jpg', 'p389.jpg'],
    'textures': ['p115.jpg', 'p123.jpg', 'p80.jpg', 'p40.jpg', 'p329.jpg', 'p32.jpg'],
  };

  /// Clusters that have a few similar photos between them.
  static const _related = [
    ('fields', 'hills & trails'),
    ('the sea', 'hills & trails'),
    ('the sea', 'fields'),
    ('home', 'desk'),
    ('textures', 'fields'),
    ('city', 'home'),
  ];

  /// Names given while the app is open (the sample keeps nothing).
  final _names = <String, String>{};

  @override
  Future<void> rename(GraphCluster cluster, String name) async {
    final t = name.trim();
    if (t.isEmpty) {
      _names.remove(cluster.id);
    } else {
      _names[cluster.id] = t;
    }
  }

  final _icons = <String, String>{};
  final _removed = <String>{};

  @override
  Future<void> setIcon(GraphCluster cluster, String icon) async {
    if (icon.isEmpty) {
      _icons.remove(cluster.id);
    } else {
      _icons[cluster.id] = icon;
    }
  }

  @override
  Future<void> remove(GraphCluster cluster, {bool removed = true}) async {
    if (removed) {
      _removed.add(cluster.id);
    } else {
      _removed.remove(cluster.id);
    }
  }

  @override
  Stream<void> get updated => const Stream.empty();

  @override
  Future<PhotoGraph> load(List<Photo> photos) async {
    final byId = {for (final p in photos) p.id: p};
    final rng = Random(11);

    final specs = [
      for (final e in groups.entries)
        if (!_removed.contains(e.key)) (e.key, e.value.map((f) => byId[f]).whereType<Photo>().toList()..sort((a, b) => a.takenAt.compareTo(b.takenAt))),
    ].where((s) => s.$2.isNotEmpty).toList();
    DateTime middle(List<Photo> ps) => ps[ps.length ~/ 2].takenAt;
    specs.sort((a, b) => middle(a.$2).compareTo(middle(b.$2)));

    final clusters = <GraphCluster>[];
    final nodes = <GraphNode>[];
    final links = <GraphLink>[];
    final members = <String, List<String>>{};

    for (var i = 0; i < specs.length; i++) {
      final (label, ps) = specs[i];
      // Rough starting spots around a circle; the physics sorts it out.
      final a = 2 * pi * i / specs.length;
      final hub = Offset(cos(a), sin(a)) * 220;
      final ids = [for (final p in ps) p.id];
      members[label] = ids;
      for (var j = 0; j < ps.length; j++) {
        nodes.add(GraphNode(
          photoId: ps[j].id,
          position: hub + Offset(rng.nextDouble() - 0.5, rng.nextDouble() - 0.5) * 120,
          clusterId: label,
        ));
        links.add(GraphLink(PhotoGraph.hubId(label), ps[j].id));
        // Similar photos within the cluster.
        if (ps.length > 1) links.add(GraphLink(ps[j].id, ps[(j + 1) % ps.length].id));
        if (ps.length > 4 && j.isEven) links.add(GraphLink(ps[j].id, ps[(j + 3) % ps.length].id));
      }
      final named = _names[label];
      clusters.add(GraphCluster(id: label, label: named ?? label, autoLabel: named == null ? null : label, word: label, icon: _icons[label], photoIds: ids, hub: hub, start: ps.first.takenAt, end: ps.last.takenAt));
    }

    for (final (x, y) in _related) {
      final a = members[x], b = members[y];
      if (a == null || b == null) continue;
      for (var k = 0; k < 2; k++) {
        links.add(GraphLink(a[rng.nextInt(a.length)], b[rng.nextInt(b.length)]));
      }
    }

    // Photos in no cluster float on their own, like Obsidian's orphans.
    final clustered = {for (final n in nodes) n.photoId};
    for (final p in photos.where((p) => !clustered.contains(p.id))) {
      final a = rng.nextDouble() * 2 * pi;
      nodes.add(GraphNode(photoId: p.id, position: Offset(cos(a), sin(a)) * 380));
    }

    return PhotoGraph(clusters: clusters, nodes: nodes, links: links);
  }
}
