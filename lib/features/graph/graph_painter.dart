import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../../core/theme/thread_theme.dart';
import '../../data/graph_models.dart';
import 'graph_sim.dart';

/// Colors of the graph. It's always dark, whatever the phone's setting.
abstract final class GraphColors {
  static const background = Color(0xFF121212);
  static const edge = Color(0xFF34363C);
  static const dot = Color(0xFF8B8D94);
  static const hub = Color(0xFFE3E3E0);
  static const label = Color(0xFF8B8D94);
  static const card = Color(0xFF232428);
  static const cardEdge = Color(0xFF2F3136);
  static const accent = Color(0xFFFF7A45);
}

/// Screen = world * scale + offset.
class Camera {
  const Camera(this.scale, this.offset);

  final double scale;
  final Offset offset;

  Offset toScreen(Offset world) => world * scale + offset;
  Offset toWorld(Offset screen) => (screen - offset) / scale;

  static Camera lerp(Camera a, Camera b, double t) =>
      Camera(ui.lerpDouble(a.scale, b.scale, t)!, Offset.lerp(a.offset, b.offset, t)!);
}

/// Draws the graph Obsidian-style: thin links, round nodes sized by their
/// links, cluster names under their nodes. Tapping a node highlights it and
/// its links in the accent color and dims the rest. Zoomed in far enough,
/// photo nodes show the photo itself, cropped to a circle.
class GraphPainter extends CustomPainter {
  GraphPainter({
    required this.sim,
    required this.graph,
    required this.camera,
    required this.selected,
    required this.highlight,
    required this.showThread,
    required this.thumbs,
    required super.repaint,
  });

  final GraphSim sim;
  final PhotoGraph graph;
  final Camera Function() camera;

  /// Index of the tapped node, if any.
  final int? selected;

  /// The tapped node and its neighbors.
  final Set<int> highlight;
  final bool showThread;

  /// Loaded thumbnails by photo id.
  final Map<String, ui.Image> thumbs;

  /// Photo nodes turn into thumbnails once they are this big on screen.
  static const thumbFrom = 9.0;
  static const thumbFull = 11.0;

  @override
  void paint(Canvas canvas, Size size) {
    final cam = camera();
    final s = cam.scale;
    final dim = selected != null;
    final view = Offset.zero & size;

    canvas.save();
    canvas.translate(cam.offset.dx, cam.offset.dy);
    canvas.scale(s);
    final px = 1 / s;

    // Links.
    final link = Paint()..strokeWidth = px;
    final lit = Paint()
      ..strokeWidth = 1.4 * px
      ..color = GraphColors.accent.withValues(alpha: 0.75);
    link.color = GraphColors.edge.withValues(alpha: dim ? 0.35 : 1);
    for (final (i, j) in sim.links) {
      final a = sim.nodes[i].position, b = sim.nodes[j].position;
      final on = dim && (i == selected || j == selected);
      canvas.drawLine(a, b, on ? lit : link);
    }

    // The time thread, dotted, through the clusters oldest to newest.
    if (showThread && graph.clusters.length > 1) {
      final pts = [
        for (final c in graph.clusters)
          if (sim.index[PhotoGraph.hubId(c.id)] case final i?) sim.nodes[i].position,
      ];
      final thread = Paint()
        ..color = GraphColors.accent.withValues(alpha: dim ? 0.35 : 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * px
        ..strokeCap = StrokeCap.round;
      _dashed(canvas, smoothPath(pts), thread, 2 * px, 5 * px);
    }

    // Nodes.
    for (var i = 0; i < sim.nodes.length; i++) {
      final n = sim.nodes[i];
      final onScreen = view.inflate(40).contains(cam.toScreen(n.position));
      if (!onScreen) continue;
      final faded = dim && !highlight.contains(i);
      final r = n.radius;
      final screenR = r * s;
      final img = n.photoId == null ? null : thumbs[n.photoId];
      final t = ((screenR - thumbFrom) / (thumbFull - thumbFrom)).clamp(0.0, 1.0);

      final base = n.hub ? GraphColors.hub : GraphColors.dot;
      canvas.drawCircle(n.position, r, Paint()..color = base.withValues(alpha: faded ? 0.18 : 1));

      if (!n.hub && img != null && t > 0) {
        canvas.save();
        canvas.clipPath(Path()..addOval(Rect.fromCircle(center: n.position, radius: r)));
        final side = min(img.width, img.height).toDouble();
        final src = Rect.fromCenter(center: Offset(img.width / 2, img.height / 2), width: side, height: side);
        canvas.drawImageRect(
          img,
          src,
          Rect.fromCircle(center: n.position, radius: r),
          Paint()
            ..color = Color.fromRGBO(255, 255, 255, faded ? t * 0.25 : t)
            ..filterQuality = FilterQuality.medium,
        );
        canvas.restore();
      }

      if (i == selected) {
        canvas.drawCircle(
          n.position,
          r + 5 * px,
          Paint()
            ..color = GraphColors.accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4 * px,
        );
      } else if (dim && highlight.contains(i) && !n.hub) {
        canvas.drawCircle(
          n.position,
          r,
          Paint()
            ..color = GraphColors.accent.withValues(alpha: 0.9)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2 * px,
        );
      }
    }
    canvas.restore();

    // Cluster names under their nodes, at screen size so they stay readable.
    for (var i = 0; i < sim.nodes.length; i++) {
      final n = sim.nodes[i];
      if (!n.hub) continue;
      final c = graph.clusters.firstWhere((c) => c.id == n.clusterId);
      final faded = dim && !highlight.contains(i);
      final p = cam.toScreen(n.position);
      final text = '${c.label} · ${c.size}';
      final style = ThreadText.mono(11, color: i == selected ? GraphColors.hub : GraphColors.label.withValues(alpha: faded ? 0.3 : 1));
      final tp = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
      // A dark outline behind the name keeps it readable over dots and links.
      final halo = TextPainter(
        text: TextSpan(
          text: text,
          style: style.copyWith(
            color: null,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4
              ..strokeJoin = StrokeJoin.round
              ..color = GraphColors.background,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // Kept on screen near the edges.
      final double x = (p.dx - tp.width / 2).clamp(6.0, max(6.0, size.width - tp.width - 6));
      halo.paint(canvas, Offset(x, p.dy + n.radius * s + 6));
      tp.paint(canvas, Offset(x, p.dy + n.radius * s + 6));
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
  bool shouldRepaint(GraphPainter old) => true;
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
