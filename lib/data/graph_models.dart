import 'dart:ui';

import 'models.dart';

/// The photo graph, already laid out. In phase 2 the helper on the Pi
/// computes this (clusters from CLIP fingerprints and time, positions from
/// a layout run) and the app only draws it.
class PhotoGraph {
  PhotoGraph({required this.size, required this.clusters, required this.nodes, required this.edges});

  /// The world the positions live in.
  final Size size;

  /// Oldest first: the time thread runs through them in this order.
  final List<GraphCluster> clusters;
  final List<GraphNode> nodes;
  final List<GraphEdge> edges;

  late final Map<String, GraphCluster> _byPhoto = {
    for (final c in clusters)
      for (final id in c.photoIds) id: c,
  };

  GraphCluster? clusterOf(String photoId) => _byPhoto[photoId];
}

class GraphCluster {
  const GraphCluster({required this.id, required this.label, required this.photoIds, required this.hub, required this.start, required this.end});

  final String id;
  final String label;

  /// Oldest first.
  final List<String> photoIds;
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
  final Offset position;

  /// Null for a photo that doesn't belong to any cluster.
  final String? clusterId;
}

/// A faint line between two points: a photo and its cluster's hub, or two
/// similar photos.
class GraphEdge {
  const GraphEdge(this.from, this.to);

  final Offset from;
  final Offset to;
}

abstract interface class GraphSource {
  Future<PhotoGraph> load(List<Photo> photos);
}
