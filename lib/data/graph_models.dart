import 'dart:ui';

import 'models.dart';

/// The photo graph: photos and clusters as nodes, joined by links between
/// similar photos. In phase 2 the helper on the Pi works out the clusters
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
}

class GraphCluster {
  const GraphCluster({required this.id, required this.label, required this.photoIds, required this.hub, required this.start, required this.end});

  final String id;
  final String label;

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
}
