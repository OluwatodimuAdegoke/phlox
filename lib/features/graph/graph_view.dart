import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/thread_theme.dart';
import '../../data/graph_models.dart';
import '../../data/models.dart';
import '../../core/widgets/thread_widgets.dart';
import '../../data/library/helper_graph.dart';
import '../../data/providers.dart';
import '../../data/settings/settings.dart';
import '../viewer/photo_viewer.dart';
import 'cluster_page.dart';
import 'rename_sheet.dart';
import 'graph_painter.dart';
import 'graph_sim.dart';

/// Whether the dotted time thread is drawn ("content · time") or not
/// ("content").
class ShowThreadNotifier extends Notifier<bool> {
  @override
  bool build() => ref.watch(settingsProvider.select((s) => s.showTimeThread));

  void set(bool on) => ref.read(settingsProvider.notifier).update((s) => s.copyWith(showTimeThread: on));

  void toggle() => set(!state);
}

final showThreadProvider = NotifierProvider<ShowThreadNotifier, bool>(ShowThreadNotifier.new);

/// The graph, Obsidian-style: photos and clusters as dots joined by links
/// between similar photos, laid out by a live physics simulation, with the
/// dotted time thread through the clusters in date order.
///
/// Pinch to zoom and drag to pan. Drag a dot and its neighbors follow.
/// Tap a cluster to highlight its links and see its card; tap a photo to
/// open it. Zoomed in, photo dots show the photos.
class GraphView extends ConsumerStatefulWidget {
  const GraphView({super.key});

  @override
  ConsumerState<GraphView> createState() => GraphViewState();
}

/// Laid-out graphs, kept while their graph data is.
final _sims = Expando<GraphSim>('graph layout');

class GraphViewState extends ConsumerState<GraphView> with TickerProviderStateMixin {
  // Made in initState, not lazily: a lazy one would first be created in
  // dispose() when the graph was never shown, which Flutter rejects.
  late final Ticker _ticker;
  late final AnimationController _camAnim;
  final _frame = ValueNotifier(0);

  /// The starting view (everything fitted), and whether we've moved away
  /// from it, which shows the center button.
  Camera _home = const Camera(1, Offset.zero);
  final _awayFromHome = ValueNotifier(false);

  /// While the refresh button is rebuilding and reloading the graph.
  final _refreshing = ValueNotifier(false);

  Future<void> _rename(GraphCluster cluster) async {
    final name = await askClusterName(context, cluster);
    if (name == null || !mounted) return;
    try {
      await ref.read(graphSourceProvider).rename(cluster, name);
      if (!mounted) return;
      ref.invalidate(graphProvider);
      await ref.read(graphProvider.future);
    } on GraphProblem catch (e) {
      if (mounted) showNote(context, e.message);
    } on Object {
      if (mounted) showNote(context, "couldn't rename it");
    }
  }

  /// Asks the helper to rebuild the graph now, waits for it, then loads
  /// it. With no helper (sample library) it just loads it again.
  Future<void> _refresh() async {
    if (_refreshing.value) return;
    _refreshing.value = true;
    try {
      final helper = ref.read(helperGraphProvider);
      if (helper != null) {
        await helper.rebuild();
        // Usually under a second; the first build after an update can take ~15 s.
        for (var i = 0; i < 45; i++) {
          await Future<void>.delayed(const Duration(seconds: 2));
          if (!mounted) return;
          if (!(await helper.status()).building) break;
        }
      }
      if (!mounted) return;
      ref.invalidate(graphProvider);
      await ref.read(graphProvider.future);
      if (mounted) showNote(context, 'graph is up to date');
    } on GraphProblem catch (e) {
      if (mounted) showNote(context, e.message);
    } on Object {
      if (mounted) showNote(context, "couldn't refresh the graph");
    } finally {
      _refreshing.value = false;
    }
  }

  PhotoGraph? _graph;
  GraphSim? _sim;
  Size? _viewport;
  Camera _cam = const Camera(1, Offset.zero);
  Camera? _camFrom, _camTo;
  double _minScale = 0.1, _maxScale = 10;

  int? _selected;
  Set<int> _highlight = const {};
  Set<int> _lit = const {};

  SimNode? _dragging;
  double _startScale = 1;
  Offset _startFocalWorld = Offset.zero;

  final _thumbs = <String, ui.Image>{};
  Map<String, Photo> _photos = const {};

  /// Glide after a flick, in pixels per second; slows down each frame.
  Offset _fling = Offset.zero;

  /// Where the finger or flick would put the camera with no edge. What's
  /// drawn ([_cam]) is this pulled back by the stretchy edge ([_soft]).
  Camera _raw = const Camera(1, Offset.zero);

  /// The curve of the current camera animation: ease in and out for
  /// "zoom in" and "center", ease out for springing back from the edge.
  Curve _camCurve = Curves.easeInOutCubic;
  Duration? _lastTick;
  final _streams = <String, (ImageStream, ImageStreamListener)>{};

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _camAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 450))..addListener(_onCamAnim);
  }

  @override
  void dispose() {
    _refreshing.dispose();
    _ticker.dispose();
    _camAnim.dispose();
    _frame.dispose();
    _awayFromHome.dispose();
    for (final (stream, listener) in _streams.values) {
      stream.removeListener(listener);
    }
    for (final image in _thumbs.values) {
      image.dispose();
    }
    super.dispose();
  }

  void _repaint() {
    _frame.value++;
    // Away once zoomed or moved noticeably from the starting view.
    final zoomed = (_cam.scale / _home.scale - 1).abs() > 0.08;
    _awayFromHome.value = zoomed || (_cam.offset - _home.offset).distance > 24;
  }

  void _tick(Duration elapsed) {
    final sim = _sim;
    if (sim == null) return;
    final dt = _lastTick == null ? 1 / 60 : (elapsed - _lastTick!).inMicroseconds / 1e6;
    _lastTick = elapsed;
    var moved = false;
    if (!sim.settled) {
      sim.step();
      moved = true;
    }
    if (_fling != Offset.zero) {
      _raw = Camera(_raw.scale, _raw.offset + _fling * dt);
      _cam = _soft(_raw);
      // Past the edge the glide slows down much faster, then springs back.
      final past = _clamp(_raw).offset != _raw.offset;
      _fling *= exp(-(past ? 16.0 : 4.0) * dt);
      if (_fling.distance < 25) {
        _fling = Offset.zero;
        _springBack();
      }
      moved = true;
    }
    if (moved) {
      _repaint();
    } else if (_dragging == null) {
      _ticker.stop();
      _lastTick = null;
      _loadVisibleThumbs();
    }
  }

  void _wake() {
    if (!_ticker.isActive) _ticker.start();
  }

  void _setup(PhotoGraph g, Size viewport) {
    // Only names changed (a rename): keep the layout, view and selection.
    final old = _graph, oldSim = _sim;
    if (old != null && oldSim != null && !identical(g, old) && g.sameShape(old)) {
      _graph = g;
      _sims[g] = oldSim;
      return;
    }
    if (!identical(g, _graph)) {
      _graph = g;
      // Reuse the layout from last time this graph was shown (switching to
      // the grid and back), so it doesn't redo the physics or jump around.
      _sim = _sims[g] ??= GraphSim(g)..warmUp();
      _selected = null;
      _highlight = const {};
      _lit = const {};
      _viewport = null;
      _wake();
    }
    if (_viewport != viewport) {
      _viewport = viewport;
      final b = _sim!.bounds().inflate(28);
      final fit = min(viewport.width / b.width, viewport.height / b.height);
      _minScale = fit * 0.5;
      _maxScale = fit * 14;
      _home = Camera(fit, Offset(viewport.width / 2, viewport.height / 2) - b.center * fit);
      _cam = _home;
      _raw = _home;
      _awayFromHome.value = false;
    }
  }

  /// Keeps the graph on screen: the middle of the view can't leave the
  /// area around the clusters, so you can't scroll off into empty space.
  Camera _clamp(Camera c) {
    final sim = _sim, v = _viewport;
    if (sim == null || v == null) return c;
    final mid = Offset(v.width / 2, v.height / 2);
    final area = sim.bounds().inflate(40);
    final world = (mid - c.offset) / c.scale;
    final kept = Offset(world.dx.clamp(area.left, area.right), world.dy.clamp(area.top, area.bottom));
    if (kept == world) return c;
    return Camera(c.scale, mid - kept * c.scale);
  }

  /// The stretchy edge: past the limit the graph still follows the
  /// finger, but less and less the further it goes (like scrolling past
  /// the end of a list on a phone), so it never stops dead.
  Camera _soft(Camera raw) => _stretch(raw, inverse: false);

  /// The raw camera that [_soft] would turn into [shown]. Used when a
  /// finger lands mid-stretch, so the graph doesn't jump.
  Camera _unsoft(Camera shown) => _stretch(shown, inverse: true);

  Camera _stretch(Camera c, {required bool inverse}) {
    final v = _viewport;
    if (v == null) return c;
    final kept = _clamp(c);
    final excess = (kept.offset - c.offset); // screen pixels past the edge
    if (excess == Offset.zero) return c;
    final dim = v.shortestSide * 0.5;
    double f(double px) {
      final a = px.abs();
      final out = inverse
          ? dim * (1 / (1 - min(a, dim * 0.999) / dim) - 1) / 0.55 // undo the curve
          : dim * (1 - 1 / (a * 0.55 / dim + 1)); // grows slower and slower, never past dim
      return px.sign * out;
    }
    return Camera(c.scale, kept.offset - Offset(f(excess.dx), f(excess.dy)));
  }

  /// If the graph was left stretched past the edge, ease it back.
  void _springBack() {
    final kept = _clamp(_cam);
    if ((kept.offset - _cam.offset).distance < 0.5) {
      _raw = _cam;
      _loadVisibleThumbs();
      return;
    }
    _animateCamera(kept, curve: Curves.easeOutCubic, duration: const Duration(milliseconds: 420));
  }

  /// Back to the starting view.
  void _recenter() {
    _fling = Offset.zero;
    _animateCamera(_home);
  }

  // Camera.

  void _onCamAnim() {
    final a = _camFrom, b = _camTo;
    if (a == null || b == null) return;
    _cam = Camera.lerp(a, b, _camCurve.transform(_camAnim.value));
    _raw = _cam;
    _loadVisibleThumbs();
    _repaint();
  }

  void _animateCamera(Camera to, {Curve curve = Curves.easeInOutCubic, Duration duration = const Duration(milliseconds: 450)}) {
    _camFrom = _cam;
    _camTo = to;
    _camCurve = curve;
    _camAnim.duration = duration;
    _camAnim.forward(from: 0);
  }

  void _zoomInOn(GraphCluster c) {
    final sim = _sim, v = _viewport;
    if (sim == null || v == null) return;
    final pts = [
      for (final n in sim.nodes)
        if (n.clusterId == c.id) n.position,
    ];
    var b = Rect.fromCenter(center: pts.first, width: 1, height: 1);
    for (final p in pts) {
      b = b.expandToInclude(Rect.fromCenter(center: p, width: 1, height: 1));
    }
    b = b.inflate(24);
    // Fill the space above the card.
    final s = min(v.width / b.width, v.height * 0.55 / b.height).clamp(_minScale, _maxScale);
    _animateCamera(_clamp(Camera(s, Offset(v.width / 2, v.height * 0.3) - b.center * s)));
  }

  // Thumbnails: load the photos once their dots are big enough to show them.

  void _loadVisibleThumbs() {
    final sim = _sim, v = _viewport;
    if (sim == null || v == null) return;
    // Cheap way out while zoomed out: no photo dot is big enough yet.
    if (_cam.scale * 7.5 < GraphPainter.thumbFrom * 0.7) return;
    final photos = _photos;
    final view = Offset.zero & v;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    for (final n in sim.nodes) {
      final id = n.photoId;
      if (id == null || _streams.containsKey(id)) continue;
      if (n.radius * _cam.scale < GraphPainter.thumbFrom * 0.7) continue;
      if (!view.inflate(60).contains(_cam.toScreen(n.position))) continue;
      final photo = photos[id];
      if (photo == null) continue;
      final stream = ResizeImage(photo.image, width: (40 * dpr).round(), policy: ResizeImagePolicy.fit).resolve(createLocalImageConfiguration(context));
      final listener = ImageStreamListener((info, _) {
        // Each listener gets its own handle on the image and must let go of it.
        _thumbs.remove(id)?.dispose();
        _thumbs[id] = info.image;
        _repaint();
      });
      stream.addListener(listener);
      _streams[id] = (stream, listener);
    }
    _forgetFarThumbs(view);
  }

  /// With a big library, zooming around would keep loading thumbnails
  /// forever. Past [maxThumbs], drop the ones far off screen.
  static const maxThumbs = 300;

  void _forgetFarThumbs(Rect view) {
    if (_streams.length <= maxThumbs) return;
    final sim = _sim;
    if (sim == null) return;
    final keep = view.inflate(view.shortestSide);
    for (final id in _streams.keys.toList()) {
      final i = sim.index[id];
      if (i != null && keep.contains(_cam.toScreen(sim.nodes[i].position))) continue;
      final (stream, listener) = _streams.remove(id)!;
      stream.removeListener(listener);
      _thumbs.remove(id)?.dispose();
    }
  }

  // Gestures.

  void _onScaleStart(ScaleStartDetails d) {
    _camAnim.stop();
    _fling = Offset.zero;
    final sim = _sim;
    if (sim == null) return;
    if (d.pointerCount == 1) {
      final hit = sim.hit(_cam.toWorld(d.localFocalPoint), 18 / _cam.scale);
      if (hit != null) {
        _dragging = hit..pinned = true;
        sim.heat();
        _wake();
        return;
      }
    }
    // Grabbing mid-stretch carries on from what's on screen.
    _raw = _unsoft(_cam);
    _startScale = _raw.scale;
    _startFocalWorld = _raw.toWorld(d.localFocalPoint);
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    final drag = _dragging;
    if (drag != null) {
      drag.position = _cam.toWorld(d.localFocalPoint);
      _repaint();
      return;
    }
    final s = (_startScale * d.scale).clamp(_minScale, _maxScale);
    _raw = Camera(s, d.localFocalPoint - _startFocalWorld * s);
    _cam = _soft(_raw);
    // Thumbnails load as you zoom in, not on every pan frame.
    if (d.scale != 1) _loadVisibleThumbs();
    _repaint();
  }

  void _onScaleEnd(ScaleEndDetails d) {
    final drag = _dragging;
    if (drag != null) {
      drag.pinned = false;
      _sim?.cool();
      _dragging = null;
      return;
    }
    // A flick keeps the graph gliding, like Obsidian.
    final v = d.velocity.pixelsPerSecond;
    if (v.distance > 120 && d.scaleVelocity.abs() < 0.2) {
      // Already past the edge: no glide, just spring back.
      if (_clamp(_raw).offset != _raw.offset) return _springBack();
      _fling = v;
      _wake();
    } else {
      _springBack();
    }
  }

  void _onTap(Offset local, Map<String, Photo> photos, List<Photo> all) {
    final sim = _sim, g = _graph;
    if (sim == null || g == null) return;
    final hit = sim.hit(_cam.toWorld(local), 18 / _cam.scale);
    if (hit == null) {
      setState(() {
        _selected = null;
        _highlight = const {};
        _lit = const {};
      });
      _repaint();
      return;
    }
    final photoId = hit.photoId;
    if (photoId != null) {
      // A photo dot: open it, like opening a note in Obsidian.
      final photo = photos[photoId];
      if (photo == null) return;
      final cluster = g.clusterOf(photoId);
      openViewer(context, photo, cluster == null ? all : [for (final id in cluster.photoIds.reversed) ?photos[id]]);
      return;
    }
    final i = sim.index[hit.id]!;
    setState(() {
      _selected = i;
      final f = sim.focus(i);
      _lit = f.lit;
      _highlight = {i, ...f.lit, ...f.tinted};
    });
    // Keep the tapped cluster clear of its card: slide it up if it's low.
    final v = _viewport;
    final p = _cam.toScreen(hit.position);
    if (v != null && (p.dy > v.height * 0.42 || p.dx < 40 || p.dx > v.width - 40)) {
      final target = Offset(p.dx.clamp(v.width * 0.25, v.width * 0.75), v.height * 0.3);
      _animateCamera(Camera(_cam.scale, _cam.offset + (target - p)));
    }
    _repaint();
  }

  /// Where a cluster's dot is on screen (for tests).
  @visibleForTesting
  Offset? hubOnScreen(String clusterId) {
    final sim = _sim;
    final i = sim?.index[PhotoGraph.hubId(clusterId)];
    return i == null ? null : _cam.toScreen(sim!.nodes[i].position);
  }

  @override
  Widget build(BuildContext context) {
    final graph = ref.watch(graphProvider);
    final photos = ref.watch(photosProvider).value ?? const <Photo>[];
    final showThread = ref.watch(showThreadProvider);
    return graph.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Center(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => ref.invalidate(graphProvider),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(e is GraphProblem ? e.message : "couldn't load the graph", textAlign: TextAlign.center, style: ThreadText.mono(12, color: GraphColors.label)),
              const SizedBox(height: 10),
              Text('tap to try again', style: ThreadText.mono(11, color: GraphColors.label.withValues(alpha: 0.6))),
            ]),
          ),
        ),
      ),
      data: (g) {
        if (g.nodes.isEmpty) {
          return Center(
            child: Text('no photos in the graph yet', style: ThreadText.mono(12, color: GraphColors.label)),
          );
        }
        final byId = {for (final p in photos) p.id: p};
        _photos = byId;
        return LayoutBuilder(
          builder: (context, box) {
            _setup(g, box.biggest);
            final sim = _sim!;
            final selectedNode = _selected == null ? null : sim.nodes[_selected!];
            final cluster = selectedNode?.hub == true ? g.clusters.firstWhere((c) => c.id == selectedNode!.clusterId) : null;
            return ClipRect(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onScaleStart: _onScaleStart,
                      onScaleUpdate: _onScaleUpdate,
                      onScaleEnd: _onScaleEnd,
                      onTapUp: (d) => _onTap(d.localPosition, byId, photos),
                      // Its own layer: redrawing the graph each frame doesn't
                      // redraw the rest of the screen.
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: GraphPainter(
                            sim: sim,
                            graph: g,
                            camera: () => _cam,
                            selected: _selected,
                            highlight: _highlight,
                            lit: _lit,
                            showThread: showThread,
                            thumbs: _thumbs,
                            repaint: _frame,
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Rebuild the graph on the Pi now and load it.
                  Positioned(
                    top: 4,
                    left: 8,
                    child: Semantics(
                      button: true,
                      label: 'refresh the graph',
                      excludeSemantics: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _refresh,
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(color: GraphColors.card, shape: BoxShape.circle, border: Border.all(color: GraphColors.cardEdge)),
                              child: ValueListenableBuilder<bool>(
                                valueListenable: _refreshing,
                                builder: (context, busy, _) => Center(
                                  child: busy
                                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.6, color: GraphColors.hub))
                                      : const ThreadIcon(ThreadIconKind.refresh, size: 18, color: GraphColors.hub),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Back to the starting view, once you've moved away.
                  Positioned(
                    top: 4,
                    right: 8,
                    child: ValueListenableBuilder<bool>(
                      valueListenable: _awayFromHome,
                      builder: (context, away, _) => IgnorePointer(
                        ignoring: !away,
                        child: AnimatedOpacity(
                          opacity: away ? 1 : 0,
                          duration: const Duration(milliseconds: 180),
                          child: Semantics(
                            button: true,
                            label: 'center the graph',
                            excludeSemantics: true,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _recenter,
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: Center(
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(color: GraphColors.card, shape: BoxShape.circle, border: Border.all(color: GraphColors.cardEdge)),
                                    child: const Center(child: ThreadIcon(ThreadIconKind.center, size: 18, color: GraphColors.hub)),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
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
                        child: SlideTransition(
                          position: Tween(begin: const Offset(0, 0.15), end: Offset.zero).animate(a),
                          child: child,
                        ),
                      ),
                      child: cluster == null
                          ? const SizedBox.shrink()
                          : _ClusterCard(
                              key: ValueKey(cluster.id),
                              cluster: cluster,
                              photos: [for (final id in cluster.photoIds.reversed) ?byId[id]],
                              onOpen: () => openCluster(context, cluster, [for (final id in cluster.photoIds.reversed) ?byId[id]]),
                              onZoom: () => _zoomInOn(cluster),
                              onRename: () => _rename(cluster),
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _ClusterCard extends StatelessWidget {
  const _ClusterCard({super.key, required this.cluster, required this.photos, required this.onOpen, required this.onZoom, required this.onRename});

  final GraphCluster cluster;

  /// Newest first.
  final List<Photo> photos;
  final VoidCallback onOpen;
  final VoidCallback onZoom;
  final VoidCallback onRename;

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
                child: GestureDetector(
                  onTap: onRename,
                  child: Text(
                    cluster.label,
                    style: ThreadText.sans(20, weight: FontWeight.w500, color: GraphColors.hub),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              Text('${cluster.size} photos · ${cluster.dateRange(DateTime.now())}', style: ThreadText.mono(11, color: GraphColors.label)),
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
              Expanded(
                child: _CardButton(label: 'Zoom in', onTap: onZoom),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CardButton(label: 'Rename', onTap: onRename),
              ),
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
