import 'dart:ui';

import 'models.dart';

/// The photo graph: photos and clusters as nodes, joined by links between
/// similar photos. The helper on the Pi (phlox-helper) works out the clusters
/// and links from CLIP fingerprints and time, plus starting positions; the
/// app runs a light physics simulation on top, Obsidian-style.
class PhotoGraph {
  PhotoGraph({required this.clusters, required this.nodes, required this.links});

  /// Oldest first: the time thread runs through them in this order.
  final List<GraphCluster> clusters;

  /// One per photo.
  final List<GraphNode> nodes;
  final List<GraphLink> links;

  late final Map<String, GraphCluster> _byPhoto = {
    for (final c in clusters)
      for (final id in c.photoIds) id: c,
  };

  GraphCluster? clusterOf(String photoId) => _byPhoto[photoId];

  /// Node id of a cluster's own node.
  static String hubId(String clusterId) => 'cluster:$clusterId';

  /// The same clusters, photos and links; names may differ.
  bool sameShape(PhotoGraph o) {
    if (o.clusters.length != clusters.length || o.nodes.length != nodes.length || o.links.length != links.length) return false;
    for (var i = 0; i < clusters.length; i++) {
      final a = clusters[i], b = o.clusters[i];
      if (a.id != b.id || a.photoIds.length != b.photoIds.length) return false;
      for (var j = 0; j < a.photoIds.length; j++) {
        if (a.photoIds[j] != b.photoIds[j]) return false;
      }
    }
    for (var i = 0; i < nodes.length; i++) {
      if (nodes[i].photoId != o.nodes[i].photoId || nodes[i].clusterId != o.nodes[i].clusterId) return false;
    }
    for (var i = 0; i < links.length; i++) {
      if (links[i].a != o.links[i].a || links[i].b != o.links[i].b) return false;
    }
    return true;
  }
}

class GraphCluster {
  const GraphCluster({required this.id, required this.label, required this.photoIds, required this.hub, required this.start, required this.end, this.autoLabel, this.word, this.icon});

  final String id;
  final String label;

  /// The word it was named with ("beach"), which picks its icon; null
  /// for clusters named by place or month.
  final String? word;

  /// Your own icon: `ti:NAME` (a Tabler icon) or `photo:ID`; null for
  /// the automatic one.
  final String? icon;

  /// The automatic name, when you've renamed it; null otherwise.
  final String? autoLabel;

  /// Oldest first.
  final List<String> photoIds;

  /// Starting position of the cluster's node.
  final Offset hub;
  final DateTime start;
  final DateTime end;

  int get size => photoIds.length;

  /// "nov – dec", "dec", or with years when not this year.
  String dateRange(DateTime now) {
    const m = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
    String f(DateTime t, {bool year = false}) => year ? '${m[t.month - 1]} ${t.year}' : m[t.month - 1];
    final years = start.year != now.year || end.year != now.year;
    final a = f(start, year: years && start.year != end.year);
    final b = f(end, year: years);
    if (start.year == end.year && start.month == end.month) return b;
    return '$a – $b';
  }
}

class GraphNode {
  const GraphNode({required this.photoId, required this.position, this.clusterId});

  final String photoId;

  /// Starting position; the simulation moves it from here.
  final Offset position;

  /// Null for a photo that doesn't belong to any cluster.
  final String? clusterId;
}

/// A link between two nodes, by node id: a photo id, or
/// [PhotoGraph.hubId] for a cluster.
class GraphLink {
  const GraphLink(this.a, this.b);

  final String a;
  final String b;
}

abstract interface class GraphSource {
  Future<PhotoGraph> load(List<Photo> photos);

  /// Gives a cluster your own name; an empty one goes back to the
  /// automatic name. Load again to see it.
  Future<void> rename(GraphCluster cluster, String name);

  /// Gives a cluster your own icon (`ti:NAME` or `photo:ID`); an
  /// empty one goes back to the automatic icon. Load again to see it.
  Future<void> setIcon(GraphCluster cluster, String icon);

  /// Removes a cluster: its photos stay, on their own. [removed] false
  /// brings it back. Load again to see it.
  Future<void> remove(GraphCluster cluster, {bool removed = true});

  /// Fires when a newer graph arrived after [load] returned; load again.
  Stream<void> get updated;
}
