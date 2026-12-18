import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/thread_theme.dart';
import '../../data/graph_models.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../viewer/photo_viewer.dart';
import 'cluster_page.dart';
import 'graph_painter.dart';

/// Whether the dotted time thread is drawn ("content · time") or not
/// ("content").
class ShowThreadNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  void toggle() => state = !state;
}

final showThreadProvider = NotifierProvider<ShowThreadNotifier, bool>(ShowThreadNotifier.new);

/// Semantic zoom, as multiples of the zoom that fits the whole graph.
const _labelsAllFrom = 1.6; // every cluster gets its label
const _thumbsFrom = 2.4; // photos start turning into thumbnails
const _thumbsFull = 3.2; // only thumbnails
const _zoomInTo = 3.6; // "Zoom in" on a cluster
const _thumbWorld = 20.0; // thumbnail size in world units

/// The graph: clusters of photos as dots joined by faint lines, and a dotted
/// time thread through the clusters in date order. Pinch to zoom: clusters
/// open up into dots, then thumbnails. Tap a cluster for its card.
class GraphView extends ConsumerStatefulWidget {
  const GraphView({super.key});

  @override
  ConsumerState<GraphView> createState() => _GraphViewState();
}

class _GraphViewState extends ConsumerState<GraphView> with SingleTickerProviderStateMixin {
  final _tc = TransformationController();
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  Animation<Matrix4>? _move;
  Size? _viewport;
  double _fit = 1;
  String? _selected;

  @override
  void initState() {
    super.initState();
    _anim.addListener(() {
      if (_move != null) _tc.value = _move!.value;
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    _tc.dispose();
    super.dispose();
  }

  double get _scale => _tc.value.getMaxScaleOnAxis();
  double get _zoom => _scale / _fit;

  Matrix4 _matrix(double scale, Offset translate) =>
      Matrix4.diagonal3Values(scale, scale, 1)..setTranslationRaw(translate.dx, translate.dy, 0);

  /// Fit the photos (not the whole world) to the screen, with room for
  /// labels around the edge.
  void _fitTo(Size viewport, PhotoGraph g) {
    _viewport = viewport;
    var bounds = Rect.fromPoints(g.nodes.first.position, g.nodes.first.position);
    for (final p in [...g.nodes.map((n) => n.position), ...g.clusters.map((c) => c.hub)]) {
      bounds = bounds.expandToInclude(Rect.fromCenter(center: p, width: 1, height: 1));
    }
    bounds = bounds.inflate(36);
    _fit = min(viewport.width / bounds.width, viewport.height / bounds.height);
    final c = bounds.center * _fit;
    _tc.value = _matrix(_fit, Offset(viewport.width / 2 - c.dx, viewport.height / 2 - c.dy));
  }

  void _animateTo(Matrix4 target) {
    _move = Matrix4Tween(begin: _tc.value, end: target).animate(CurvedAnimation(parent: _anim, curve: Curves.easeInOutCubic));
    _anim.forward(from: 0);
  }

  void _zoomInOn(GraphCluster c) {
    final v = _viewport;
    if (v == null) return;
    final s = _fit * _zoomInTo;
    // Center the cluster in the space above the card.
    _animateTo(_matrix(s, Offset(v.width / 2 - c.hub.dx * s, v.height * 0.36 - c.hub.dy * s)));
  }

  void _onTap(Offset world, PhotoGraph g, Map<String, Photo> photos, List<Photo> all) {
    final px = 1 / _scale;
    // Zoomed in: a tap on a thumbnail opens the photo.
    if (_zoom >= _thumbsFrom) {
      for (final n in g.nodes) {
        if ((n.position - world).distance <= _thumbWorld / 2 + 2 * px) {
          final photo = photos[n.photoId];
          if (photo == null) return;
          final cluster = g.clusterOf(n.photoId);
          final list = cluster == null ? all : [for (final id in cluster.photoIds.reversed) ?photos[id]];
          openViewer(context, photo, list);
          return;
        }
      }
    }
    // A tap near a hub, or on one of its photos, selects that cluster.
    GraphCluster? hit;
    var best = double.infinity;
    for (final c in g.clusters) {
      final d = (c.hub - world).distance;
      if (d < 28 * px && d < best) {
        best = d;
        hit = c;
      }
    }
    if (hit == null) {
      for (final n in g.nodes) {
        if (n.clusterId != null && (n.position - world).distance < 16 * px) {
          hit = g.clusters.firstWhere((c) => c.id == n.clusterId);
          break;
        }
      }
    }
    setState(() => _selected = hit?.id);
  }

  @override
  Widget build(BuildContext context) {
    final graph = ref.watch(graphProvider);
    final photos = ref.watch(photosProvider).value ?? const <Photo>[];
    final showThread = ref.watch(showThreadProvider);
    return graph.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Center(child: Text("couldn't load the graph", style: ThreadText.mono(12, color: GraphColors.label))),
      data: (g) {
        if (g.nodes.isEmpty) {
          return Center(child: Text('no photos in the graph yet', style: ThreadText.mono(12, color: GraphColors.label)));
        }
        final byId = {for (final p in photos) p.id: p};
        return LayoutBuilder(builder: (context, box) {
          final size = box.biggest;
          if (_viewport != size) _fitTo(size, g);
          return ClipRect(
            child: Stack(
              children: [
                InteractiveViewer(
                  transformationController: _tc,
                  constrained: false,
                  minScale: _fit * 0.8,
                  maxScale: _fit * 10,
                  boundaryMargin: const EdgeInsets.all(400),
                  onInteractionStart: (_) => _anim.stop(),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _onTap(d.localPosition, g, byId, photos),
                    child: SizedBox.fromSize(
                      size: g.size,
                      child: ListenableBuilder(
                        listenable: _tc,
                        builder: (context, _) => _World(graph: g, photos: byId, zoom: _zoom, scale: _scale, selected: _selected, showThread: showThread),
                      ),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: ListenableBuilder(
                    listenable: _tc,
                    builder: (context, _) => _Labels(graph: g, matrix: _tc.value, zoom: _zoom, selected: _selected),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(position: Tween(begin: const Offset(0, 0.15), end: Offset.zero).animate(a), child: child),
                    ),
                    child: _selected == null
                        ? const SizedBox.shrink()
                        : () {
                            final c = g.clusters.firstWhere((c) => c.id == _selected);
                            return _ClusterCard(
                              key: ValueKey(c.id),
                              cluster: c,
                              photos: [for (final id in c.photoIds.reversed) ?byId[id]],
                              onOpen: () => openCluster(context, c, [for (final id in c.photoIds.reversed) ?byId[id]]),
                              onZoom: () => _zoomInOn(c),
                            );
                          }(),
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }
}

/// Everything that lives in world coordinates and scales with the zoom.
class _World extends StatelessWidget {
  const _World({required this.graph, required this.photos, required this.zoom, required this.scale, required this.selected, required this.showThread});

  final PhotoGraph graph;
  final Map<String, Photo> photos;
  final double zoom;
  final double scale;
  final String? selected;
  final bool showThread;

  @override
  Widget build(BuildContext context) {
    final thumbs = ((zoom - _thumbsFrom) / (_thumbsFull - _thumbsFrom)).clamp(0.0, 1.0);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: GraphPainter(
              graph: graph,
              scale: scale,
              selectedId: selected,
              showThread: showThread,
              thumbs: thumbs,
            ),
          ),
        ),
        if (thumbs > 0)
          for (final n in graph.nodes)
            if (n.clusterId != null && photos[n.photoId] != null)
              Positioned(
                left: n.position.dx - _thumbWorld / 2,
                top: n.position.dy - _thumbWorld / 2,
                width: _thumbWorld,
                height: _thumbWorld,
                child: Opacity(
                  opacity: thumbs,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: Image(
                      // Decoded for the deepest zoom so it stays sharp.
                      image: ResizeImage(photos[n.photoId]!.image, width: (_thumbWorld * 5 * dpr).round(), policy: ResizeImagePolicy.fit),
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
              ),
      ],
    );
  }
}

/// Cluster names and the time ends, drawn at screen size on top of the
/// zoomed graph so they stay readable.
class _Labels extends StatelessWidget {
  const _Labels({required this.graph, required this.matrix, required this.zoom, required this.selected});

  final PhotoGraph graph;
  final Matrix4 matrix;
  final double zoom;
  final String? selected;

  @override
  Widget build(BuildContext context) {
    Offset screen(Offset world) => MatrixUtils.transformPoint(matrix, world);
    final sizes = graph.clusters.map((c) => c.size).toList()..sort();
    final bigEnough = sizes.isEmpty ? 0 : sizes[sizes.length ~/ 2];
    const months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
    final children = <Widget>[];

    for (final c in graph.clusters) {
      final show = c.id == selected || zoom >= _labelsAllFrom || c.size >= bigEnough;
      if (!show) continue;
      final p = screen(c.hub);
      final text = '${c.label} · ${c.size}';
      // Near the right edge, put the label on the left of the hub instead.
      final width = text.length * 6.8;
      final flip = p.dx + 14 + width > MediaQuery.sizeOf(context).width - 8;
      children.add(Positioned(
        left: flip ? p.dx - 14 - width : p.dx + 14,
        top: p.dy - 18,
        child: Text(
          text,
          style: ThreadText.mono(11, color: c.id == selected ? GraphColors.hub : GraphColors.label),
        ),
      ));
    }

    // The months at each end of the time thread.
    if (graph.clusters.length > 1) {
      final first = graph.clusters.first;
      final last = graph.clusters.last;
      final a = screen(first.hub);
      final b = screen(last.hub);
      children
        ..add(Positioned(left: a.dx - 34, top: a.dy - 34, child: Text(months[first.start.month - 1], style: ThreadText.mono(11, color: GraphColors.dot))))
        ..add(Positioned(left: b.dx + 8, top: b.dy + 18, child: Text(months[last.end.month - 1], style: ThreadText.mono(11, color: GraphColors.dot))));
    }
    return Stack(children: children);
  }
}

class _ClusterCard extends StatelessWidget {
  const _ClusterCard({super.key, required this.cluster, required this.photos, required this.onOpen, required this.onZoom});

  final GraphCluster cluster;

  /// Newest first.
  final List<Photo> photos;
  final VoidCallback onOpen;
  final VoidCallback onZoom;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: GraphColors.card,
        border: Border.all(color: GraphColors.cardEdge),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(cluster.label, style: ThreadText.sans(20, weight: FontWeight.w500, color: GraphColors.hub), overflow: TextOverflow.ellipsis),
              ),
              Text(
                '${cluster.size} photos · ${cluster.dateRange(DateTime.now())}',
                style: ThreadText.mono(11, color: GraphColors.label),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < 5; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: i < photos.length
                        ? GestureDetector(
                            onTap: () => openViewer(context, photos[i], photos),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Image(
                                image: ResizeImage(photos[i].image, width: 200, policy: ResizeImagePolicy.fit),
                                fit: BoxFit.cover,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _CardButton(label: 'Open cluster', filled: true, onTap: onOpen),
              ),
              const SizedBox(width: 8),
              Expanded(child: _CardButton(label: 'Zoom in', onTap: onZoom)),
            ],
          ),
        ],
      ),
    );
  }
}

class _CardButton extends StatelessWidget {
  const _CardButton({required this.label, required this.onTap, this.filled = false});

  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled ? GraphColors.hub : null,
            border: filled ? null : Border.all(color: GraphColors.edge),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: ThreadText.sans(15, weight: filled ? FontWeight.w500 : FontWeight.w400, color: filled ? GraphColors.background : GraphColors.hub),
          ),
        ),
      ),
    );
  }
}
