import 'dart:math';
import 'dart:typed_data';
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
    this.lit = const {},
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

  /// Nodes whose link to the selected one lights up orange. Highlighted
  /// nodes not in here (the rest of a big group) only get a faint tint.
  final Set<int> lit;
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
    final litPaint = Paint()
      ..strokeWidth = 1.4 * px
      ..color = GraphColors.accent.withValues(alpha: 0.75);
    link.color = GraphColors.edge.withValues(alpha: dim ? 0.35 : 1);
    // All links in one draw call (and the lit ones in a second), which
    // keeps panning smooth.
    final plain = Float32List(sim.links.length * 4);
    final hot = <double>[];
    var k = 0;
    for (final (i, j) in sim.links) {
      final a = sim.nodes[i].position, b = sim.nodes[j].position;
      if (dim && ((i == selected && lit.contains(j)) || (j == selected && lit.contains(i)))) {
        hot.addAll([a.dx, a.dy, b.dx, b.dy]);
      } else {
        plain
          ..[k++] = a.dx
          ..[k++] = a.dy
          ..[k++] = b.dx
          ..[k++] = b.dy;
      }
    }
    canvas.drawRawPoints(ui.PointMode.lines, Float32List.sublistView(plain, 0, k), link);
    if (hot.isNotEmpty) canvas.drawRawPoints(ui.PointMode.lines, Float32List.fromList(hot), litPaint);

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
      // Straight from cluster to cluster.
      _dashedLines(canvas, pts, thread, 2 * px, 5 * px);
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
        // The photo, center-cropped into the circle (a shader, not a clip,
        // which is much cheaper per frame).
        final side = min(img.width, img.height).toDouble();
        final k = 2 * r / side;
        final tx = n.position.dx - r - (img.width - side) / 2 * k;
        final ty = n.position.dy - r - (img.height - side) / 2 * k;
        final m = Float64List(16)
          ..[0] = k
          ..[5] = k
          ..[10] = 1
          ..[12] = tx
          ..[13] = ty
          ..[15] = 1;
        canvas.drawCircle(
          n.position,
          r,
          Paint()
            ..shader = ImageShader(img, TileMode.clamp, TileMode.clamp, m, filterQuality: FilterQuality.medium)
            ..color = Color.fromRGBO(255, 255, 255, faded ? t * 0.25 : t),
        );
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
            ..color = GraphColors.accent.withValues(alpha: lit.contains(i) ? 0.9 : 0.3)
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
      final (tp, halo) = _label('${c.label} · ${c.size}', i == selected ? GraphColors.hub : GraphColors.label.withValues(alpha: faded ? 0.3 : 1));
      // Kept on screen near the edges.
      final double x = (p.dx - tp.width / 2).clamp(6.0, max(6.0, size.width - tp.width - 6));
      halo.paint(canvas, Offset(x, p.dy + n.radius * s + 6));
      tp.paint(canvas, Offset(x, p.dy + n.radius * s + 6));
    }
  }

  /// Dashes along straight lines through [pts], all in one path.
  void _dashedLines(Canvas canvas, List<Offset> pts, Paint paint, double dash, double gap) {
    final path = Path();
    for (var i = 0; i + 1 < pts.length; i++) {
      final a = pts[i], d = pts[i + 1] - a;
      final len = d.distance;
      if (len == 0) continue;
      final dir = d / len;
      for (var t = 0.0; t < len; t += dash + gap) {
        final p = a + dir * t, q = a + dir * min(t + dash, len);
        path
          ..moveTo(p.dx, p.dy)
          ..lineTo(q.dx, q.dy);
      }
    }
    canvas.drawPath(path, paint);
  }

  /// Laid-out names, reused across frames: laying out text every frame
  /// while panning was a big part of the stutter.
  static final _labels = <(String, int), (TextPainter, TextPainter)>{};

  static (TextPainter, TextPainter) _label(String text, Color color) {
    // Names change (renames, new photos): start over now and then, so the
    // cache doesn't grow for good.
    if (_labels.length > 400) {
      for (final (a, b) in _labels.values) {
        a.dispose();
        b.dispose();
      }
      _labels.clear();
    }
    return _labels.putIfAbsent((text, color.toARGB32()), () {
      final style = ThreadText.mono(11, color: color);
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
      return (tp, halo);
    });
  }

  @override
  bool shouldRepaint(GraphPainter old) => true;
}
