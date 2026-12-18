import 'dart:math';

import 'package:flutter/rendering.dart';

import '../../data/graph_models.dart';

/// Colors of the graph. It's always dark, whatever the phone's setting.
abstract final class GraphColors {
  static const background = Color(0xFF121212);
  static const edge = Color(0xFF3A3C42);
  static const dot = Color(0xFF6B6E76);
  static const hub = Color(0xFFE3E3E0);
  static const label = Color(0xFF8B8D94);
  static const card = Color(0xFF232428);
  static const cardEdge = Color(0xFF2F3136);
  static const accent = Color(0xFFFF7A45);
}

/// Hub size grows with the cluster: 9 photos → 5, 46 → 8 (screen pixels).
double hubRadius(GraphCluster c) => 3 + 0.75 * sqrt(c.size);

/// Draws the graph in world coordinates. Strokes and dots are divided by
/// [scale] so they stay the same size on screen at any zoom: zooming in
/// spreads the photos apart instead of making the dots bigger.
class GraphPainter extends CustomPainter {
  GraphPainter({
    required this.graph,
    required this.scale,
    required this.selectedId,
    required this.showThread,
    required this.thumbs,
  });

  final PhotoGraph graph;
  final double scale;
  final String? selectedId;
  final bool showThread;

  /// 0 = dots, 1 = thumbnails fully shown (dots hidden).
  final double thumbs;

  @override
  void paint(Canvas canvas, Size size) {
    final px = 1 / scale;

    final edgePaint = Paint()
      ..color = GraphColors.edge
      ..strokeWidth = px;
    for (final e in graph.edges) {
      canvas.drawLine(e.from, e.to, edgePaint);
    }

    if (showThread && graph.clusters.length > 1) {
      final thread = Paint()
        ..color = GraphColors.accent.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * px
        ..strokeCap = StrokeCap.round;
      _dashed(canvas, smoothPath([for (final c in graph.clusters) c.hub]), thread, 2 * px, 4 * px);
    }

    final dotPaint = Paint()..color = GraphColors.dot.withValues(alpha: 1 - thumbs);
    for (final n in graph.nodes) {
      if (n.clusterId == null) {
        canvas.drawCircle(n.position, 2.5 * px, Paint()..color = GraphColors.dot);
      } else if (thumbs < 1) {
        canvas.drawCircle(n.position, 3 * px, dotPaint);
      }
    }

    for (final c in graph.clusters) {
      if (c.id == selectedId) {
        canvas.drawCircle(
          c.hub,
          15 * px,
          Paint()
            ..color = GraphColors.accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2 * px,
        );
      }
      canvas.drawCircle(c.hub, hubRadius(c) * px, Paint()..color = GraphColors.hub);
    }
  }

  void _dashed(Canvas canvas, Path path, Paint paint, double dash, double gap) {
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += dash + gap) {
        canvas.drawPath(m.extractPath(d, min(d + dash, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(GraphPainter old) =>
      old.graph != graph || old.scale != scale || old.selectedId != selectedId || old.showThread != showThread || old.thumbs != thumbs;
}

/// A smooth curve through [points] (Catmull-Rom turned into cubic curves).
Path smoothPath(List<Offset> points) {
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  Offset at(int i) => points[i.clamp(0, points.length - 1)];
  for (var i = 0; i < points.length - 1; i++) {
    final c1 = at(i) + (at(i + 1) - at(i - 1)) / 6;
    final c2 = at(i + 1) - (at(i + 2) - at(i)) / 6;
    path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, at(i + 1).dx, at(i + 1).dy);
  }
  return path;
}
