import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/icons/tabler_icons.dart';
import '../../core/theme/phlox_theme.dart';
import '../../data/graph_models.dart';
import '../../data/models.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../../core/widgets/retry_image.dart';
import '../../data/library/helper_graph.dart';
import '../../data/providers.dart';
import '../../data/settings/settings.dart';
import '../viewer/photo_viewer.dart';
import 'cluster_icons.dart';
import 'cluster_page.dart';
import 'cluster_sheets.dart';
import 'rename_sheet.dart';
import 'graph_painter.dart';
import 'graph_sim.dart';
import '../../core/widgets/pressable.dart';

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

/// Each graph's cluster icons, by cluster id.
final _icons = Expando<Map<String, ClusterIcon>>('cluster icons');

Map<String, ClusterIcon> iconsOf(PhotoGraph g) => _icons[g] ??= {for (final c in g.clusters) c.id: ClusterIcon.of(c)};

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

  /// A tick on the refresh button for a moment once it's done.
  final _done = ValueNotifier(false);

  /// A short note over the graph, in its own dark colours (not the app's
  /// bottom bar, which stood out white against it).
  final _note = ValueNotifier<_Note?>(null);
  Timer? _noteTimer;

  void _say(String text, {String? action, VoidCallback? onAction}) {
    _noteTimer?.cancel();
    _note.value = _Note(text, action: action, onAction: onAction);
    _noteTimer = Timer(Duration(seconds: action == null ? 3 : 5), () => _note.value = null);
  }

  void _flashDone() {
    _done.value = true;
    Timer(const Duration(milliseconds: 1500), () {
      if (mounted) _done.value = false;
    });
  }

  Future<void> _rename(GraphCluster cluster) async {
    final name = await askClusterName(context, cluster);
    if (name == null || !mounted) return;
    try {
      await ref.read(graphSourceProvider).rename(cluster, name);
      if (!mounted) return;
      ref.invalidate(graphProvider);
      await ref.read(graphProvider.future);
    } on GraphProblem catch (e) {
      if (mounted) _say(e.message);
    } on Object {
      if (mounted) _say("couldn't rename it");
    }
  }

  /// Rename, change icon or remove.
  Future<void> _edit(GraphCluster cluster, List<Photo> photos) async {
    final what = await askClusterEdit(context, cluster);
    if (what == null || !mounted) return;
    switch (what) {
      case ClusterEdit.rename:
        return _rename(cluster);
      case ClusterEdit.icon:
        final icon = await pickClusterIcon(context, cluster, photos);
        if (icon == null || !mounted) return;
        await _change(() => ref.read(graphSourceProvider).setIcon(cluster, icon), "couldn't change the icon");
      case ClusterEdit.remove:
        final ok = await _change(() => ref.read(graphSourceProvider).remove(cluster), "couldn't remove it");
        if (!ok || !mounted) return;
        setState(() {
          _selected = null;
          _highlight = const {};
          _lit = const {};
        });
        _say('cluster removed', action: 'undo', onAction: () {
          _change(() => ref.read(graphSourceProvider).remove(cluster, removed: false), "couldn't bring it back");
        });
    }
  }

  /// Sends a change to the helper, then loads the graph again. Returns
  /// whether it worked.
  Future<bool> _change(Future<void> Function() send, String failed) async {
    try {
      await send();
      if (!mounted) return false;
      ref.invalidate(graphProvider);
      await ref.read(graphProvider.future);
      return true;
    } on GraphProblem catch (e) {
      if (mounted) _say(e.message);
    } on Object {
      if (mounted) _say(failed);
    }
    return false;
  }

  /// Asks the helper to rebuild the graph now, waits for it, then loads
  /// it. With no helper (sample library) it just loads it again.
  Future<void> _refresh() async {
    if (_refreshing.value) return;
    _refreshing.value = true;
    try {
      await ref.read(helperGraphProvider)?.rebuildAndWait();
      if (!mounted) return;
      ref.invalidate(graphProvider);
      await ref.read(graphProvider.future);
      if (mounted) _flashDone();
    } on GraphProblem catch (e) {
      if (mounted) _say(e.message);
    } on Object {
      if (mounted) _say("couldn't refresh the graph");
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
  int _ticks = 0;
  final _streams = <String, (ImageStream, ImageStreamListener)>{};

  /// Failed tries per photo dot, for waiting longer each time.
  final _thumbTries = <String, int>{};

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _camAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 450))..addListener(_onCamAnim);
  }

  @override
  void dispose() {
    _refreshing.dispose();
    _noteTimer?.cancel();
    _note.dispose();
    _done.dispose();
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
      // Photos load while it's still settling, not only once it stops.
      if (++_ticks % 30 == 0) _loadVisibleThumbs();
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
    // Only names or icons changed: keep the layout, view and selection.
    final old = _graph, oldSim = _sim;
    if (!identical(g, old)) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _loadVisibleThumbs() : null);
    if (old != null && oldSim != null && !identical(g, old) && g.sameShape(old)) {
      _graph = g;
      _sims[g] = oldSim;
      return;
    }
    if (!identical(g, _graph)) {
      _graph = g;
      // Reuse the layout from last time this graph was shown (switching to
      // the grid and back), so it doesn't redo the physics or jump around.
      var sim = _sims[g];
      var carried = false;
      if (sim == null) {
        sim = GraphSim(g);
        // A few photos more or less (a backup running): carry on from the
        // layout on screen and keep the view, instead of starting over.
        carried = oldSim != null && sim.adopt(oldSim);
        if (!carried) sim.warmUp();
        _sims[g] = sim;
      }
      final selectedId = _selected == null || oldSim == null ? null : oldSim.nodes[_selected!].id;
      _sim = sim;
      _selected = carried && selectedId != null ? sim.index[selectedId] : null;
      if (_selected != null) {
        final f = sim.focus(_selected!);
        _lit = f.lit;
        _highlight = {_selected!, ...f.lit, ...f.tinted};
      } else {
        _highlight = const {};
        _lit = const {};
      }
      if (carried && _viewport == viewport) {
        _fit(viewport, move: false);
      } else {
        _viewport = null;
      }
      _wake();
    }
    if (_viewport != viewport) {
      _viewport = viewport;
      _fit(viewport, move: true);
    }
  }

  /// How far it opens zoomed in, compared with fitting everything.
  static const openZoom = 2.2;

  /// Works out the starting view: zoomed in on the newest cluster (the
  /// end of the time thread), or the middle when there are no clusters.
  /// [move] puts the camera there.
  void _fit(Size viewport, {required bool move}) {
    final sim = _sim!, g = _graph!;
    final b = sim.bounds().inflate(28);
    final fit = min(viewport.width / b.width, viewport.height / b.height);
    _minScale = fit * 0.5;
    _maxScale = fit * 14;
    var focus = b.center;
    if (g.clusters.isNotEmpty) {
      final i = sim.index[PhotoGraph.hubId(g.clusters.last.id)];
      if (i != null) focus = sim.nodes[i].position;
    }
    final scale = min(fit * openZoom, _maxScale);
    _home = _clamp(Camera(scale, Offset(viewport.width / 2, viewport.height * 0.42) - focus * scale));
    if (!move) {
      _repaint();
      return;
    }
    _cam = _home;
    _raw = _home;
    _awayFromHome.value = false;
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
    final sim = _sim, v = _viewport, g = _graph;
    if (sim == null || v == null || g == null) return;
    final photos = _photos;
    // Photos picked as cluster icons, whatever the zoom.
    for (final icon in iconsOf(g).values) {
      if (icon case PhotoIcon(:final photoId) when !_streams.containsKey(photoId)) {
        if (photos[photoId] case final photo?) _loadThumb(photoId, photo);
      }
    }
    // Cheap way out while zoomed out: no photo dot is big enough yet.
    if (_cam.scale * 7.5 < GraphPainter.thumbFrom * 0.7) return;
    final view = Offset.zero & v;
    for (final n in sim.nodes) {
      final id = n.photoId;
      if (id == null || _streams.containsKey(id)) continue;
      if (n.radius * _cam.scale < GraphPainter.thumbFrom * 0.7) continue;
      if (!view.inflate(60).contains(_cam.toScreen(n.position))) continue;
      final photo = photos[id];
      if (photo == null) continue;
      _loadThumb(id, photo);
    }
    _forgetFarThumbs(view);
  }

  void _loadThumb(String id, Photo photo) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final provider = ResizeImage(photo.image, width: (40 * dpr).round(), policy: ResizeImagePolicy.fit);
    final stream = provider.resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener(
      (info, _) {
        // Each listener gets its own handle on the image and must let go of it.
        _thumbs.remove(id)?.dispose();
        _thumbs[id] = info.image;
        _thumbTries.remove(id);
        _repaint();
      },
      // The Pi was busy or away: try again a bit later (3 s, 12 s, 27 s,
      // then every minute), like the photo grid does.
      onError: (_, _) {
        final tries = (_thumbTries[id] ?? 0) + 1;
        _thumbTries[id] = tries;
        Future<void>.delayed(Duration(seconds: min(60, 3 * tries * tries)), () async {
          if (!mounted) return;
          final s = _streams.remove(id);
          s?.$1.removeListener(s.$2);
          await provider.evict();
          if (mounted) _loadVisibleThumbs();
        });
      },
    );
    stream.addListener(listener);
    _streams[id] = (stream, listener);
  }

  /// With a big library, zooming around would keep loading thumbnails
  /// forever. Past [maxThumbs], drop the ones far off screen.
  static const maxThumbs = 300;

  void _forgetFarThumbs(Rect view) {
    if (_streams.length <= maxThumbs) return;
    final sim = _sim;
    if (sim == null) return;
    final keep = view.inflate(view.shortestSide);
    final icons = {for (final i in iconsOf(_graph!).values) if (i is PhotoIcon) i.photoId};
    for (final id in _streams.keys.toList()) {
      if (icons.contains(id)) continue;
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
    // While it reloads (new photos, a rename), the graph on screen stays.
    return graph.when(
      skipLoadingOnReload: true,
      skipError: true,
      loading: () => Center(
        child: Text('loading the graph…', style: PhloxText.mono(12, color: GraphColors.label)),
      ),
      error: (e, _) => Center(
        child: Pressable(
          behavior: HitTestBehavior.opaque,
          onTap: () => ref.invalidate(graphProvider),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(e is GraphProblem ? e.message : "couldn't load the graph", textAlign: TextAlign.center, style: PhloxText.mono(12, color: GraphColors.label)),
              const SizedBox(height: 10),
              Text('tap to try again', style: PhloxText.mono(11, color: GraphColors.label.withValues(alpha: 0.6))),
            ]),
          ),
        ),
      ),
      data: (g) {
        if (g.nodes.isEmpty) {
          return Center(
            child: Text('no photos in the graph yet', style: PhloxText.mono(12, color: GraphColors.label)),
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
                            icons: iconsOf(g),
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
                    child: ListenableBuilder(
                      listenable: Listenable.merge([_refreshing, _done]),
                      builder: (context, _) => _RoundButton(
                        label: _done.value ? 'graph is up to date' : 'refresh the graph',
                        onTap: _refresh,
                        child: _refreshing.value
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.6, color: GraphColors.hub))
                            : _done.value
                                ? TablerGlyph(tablerIcons['check']!, size: 18, color: GraphColors.accent)
                                : const PhloxIcon(PhloxIconKind.refresh, size: 18, color: GraphColors.hub),
                      ),
                    ),
                  ),
                  // Notes: under the buttons, centred.
                  Positioned(
                    top: 52,
                    left: 24,
                    right: 24,
                    child: ValueListenableBuilder<_Note?>(
                      valueListenable: _note,
                      builder: (context, note, _) => AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: note == null
                            ? const SizedBox.shrink()
                            : Center(
                                key: ValueKey(note),
                                child: _NotePill(
                                  note: note,
                                  onAction: () {
                                    _note.value = null;
                                    note.onAction?.call();
                                  },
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
                          child: _RoundButton(
                            label: 'center the graph',
                            onTap: _recenter,
                            child: const PhloxIcon(PhloxIconKind.center, size: 18, color: GraphColors.hub),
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
                              icon: iconsOf(g)[cluster.id],
                              onZoom: () => _zoomInOn(cluster),
                              onRename: () => _rename(cluster),
                              onEdit: () => _edit(cluster, [for (final id in cluster.photoIds.reversed) ?byId[id]]),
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

class _Note {
  _Note(this.text, {this.action, this.onAction});

  final String text;
  final String? action;
  final VoidCallback? onAction;
}

/// A note over the graph: dark, small, with an optional button ("undo").
class _NotePill extends StatelessWidget {
  const _NotePill({required this.note, required this.onAction});

  final _Note note;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Container(
          padding: EdgeInsets.fromLTRB(14, 8, note.action == null ? 14 : 4, 8),
          decoration: BoxDecoration(color: GraphColors.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: GraphColors.cardEdge)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(note.text, style: PhloxText.mono(12, color: GraphColors.hub), textAlign: TextAlign.center)),
              if (note.action case final action?)
                Pressable(
                  behavior: HitTestBehavior.opaque,
                  onTap: onAction,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    child: Text(action, style: PhloxText.mono(12, color: GraphColors.accent)),
                  ),
                ),
            ],
          ),
        ),
      );
}

/// A small round button over the graph (refresh, center).
class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.label, required this.onTap, required this.child});

  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Pressable(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: GraphColors.card, shape: BoxShape.circle, border: Border.all(color: GraphColors.cardEdge)),
                child: Center(child: child),
              ),
            ),
          ),
        ),
      );
}

class _ClusterCard extends StatelessWidget {
  const _ClusterCard({super.key, required this.cluster, required this.photos, required this.icon, required this.onOpen, required this.onZoom, required this.onRename, required this.onEdit});

  final GraphCluster cluster;
  final ClusterIcon? icon;
  final VoidCallback onEdit;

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
              if (icon case final icon?) ...[
                Pressable(onTap: onEdit, child: _CardIcon(icon: icon, photos: photos)),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Pressable(
                  onTap: onRename,
                  child: Text(
                    cluster.label,
                    style: PhloxText.sans(20, weight: FontWeight.w500, color: GraphColors.hub),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              Text('${cluster.size} photos · ${cluster.dateRange(DateTime.now())}', style: PhloxText.mono(11, color: GraphColors.label)),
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
                        ? Pressable(
                            onTap: () => openViewer(context, photos[i], photos),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: RetryImage(image: ResizeImage(photos[i].image, width: 200, policy: ResizeImagePolicy.fit)),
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
                child: _CardButton(label: 'Edit', onTap: onEdit),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The cluster's icon beside its name on the card.
class _CardIcon extends StatelessWidget {
  const _CardIcon({required this.icon, required this.photos});

  final ClusterIcon icon;
  final List<Photo> photos;

  @override
  Widget build(BuildContext context) {
    const size = 30.0;
    final Widget inside = switch (icon) {
      GlyphIcon(:final code) => TablerGlyph(code, size: 18, color: GraphColors.background),
      PhotoIcon(:final photoId) => switch (photos.where((p) => p.id == photoId).firstOrNull) {
          final p? => ClipOval(child: RetryImage(image: ResizeImage(p.image, width: 120, policy: ResizeImagePolicy.fit))),
          null => TablerGlyph(tablerIcons['photo']!, size: 18, color: GraphColors.background),
        },
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: GraphColors.hub, shape: BoxShape.circle),
      child: SizedBox.square(dimension: icon is PhotoIcon ? size : null, child: Center(child: inside)),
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
      child: Pressable(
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
            style: PhloxText.sans(15, weight: filled ? FontWeight.w500 : FontWeight.w400, color: filled ? GraphColors.background : GraphColors.hub),
          ),
        ),
      ),
    );
  }
}
