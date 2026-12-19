import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phlox/app.dart';
import 'package:phlox/data/graph_models.dart';
import 'package:phlox/data/providers.dart';
import 'package:phlox/core/widgets/phlox_widgets.dart';
import 'package:phlox/features/graph/graph_sim.dart';
import 'package:phlox/features/graph/graph_view.dart';

void main() {
  test('simulation settles and keeps nodes apart', () {
    final g = PhotoGraph(
      clusters: [GraphCluster(id: 'a', label: 'a', photoIds: const ['x', 'y', 'z'], hub: Offset.zero, start: DateTime(2026), end: DateTime(2026))],
      nodes: const [
        GraphNode(photoId: 'x', position: Offset(1, 0), clusterId: 'a'),
        GraphNode(photoId: 'y', position: Offset(0, 1), clusterId: 'a'),
        GraphNode(photoId: 'z', position: Offset(1, 1), clusterId: 'a'),
      ],
      links: [for (final id in ['x', 'y', 'z']) GraphLink(PhotoGraph.hubId('a'), id)],
    );
    final sim = GraphSim(g);
    var steps = 0;
    while (!sim.settled && steps < 2000) {
      sim.step();
      steps++;
    }
    expect(sim.settled, isTrue);
    for (var i = 0; i < sim.nodes.length; i++) {
      for (var j = i + 1; j < sim.nodes.length; j++) {
        expect((sim.nodes[i].position - sim.nodes[j].position).distance, greaterThan(10));
      }
    }
  });

  test('a big group lights only its nearest links', () {
    PhotoGraph group(int n) => PhotoGraph(
          clusters: [GraphCluster(id: 'a', label: 'a', photoIds: [for (var k = 0; k < n; k++) 'p$k'], hub: Offset.zero, start: DateTime(2026), end: DateTime(2026))],
          nodes: [for (var k = 0; k < n; k++) GraphNode(photoId: 'p$k', position: Offset(10.0 + k, 0), clusterId: 'a')],
          links: [for (var k = 0; k < n; k++) GraphLink(PhotoGraph.hubId('a'), 'p$k')],
        );

    final small = GraphSim(group(8));
    final s = small.focus(small.index[PhotoGraph.hubId('a')]!);
    expect(s.lit.length, 8);
    expect(s.tinted, isEmpty);

    final big = GraphSim(group(60));
    final hub = big.index[PhotoGraph.hubId('a')]!;
    final b = big.focus(hub);
    expect(b.lit.length, GraphSim.litLimit);
    expect(b.tinted.length, 60 - GraphSim.litLimit);
    // The lit ones are the nearest to the group's dot.
    final far = b.lit.map((i) => (big.nodes[i].position - big.nodes[hub].position).distance).reduce(max);
    final nearTinted = b.tinted.map((i) => (big.nodes[i].position - big.nodes[hub].position).distance).reduce(min);
    expect(far, lessThanOrEqualTo(nearTinted));
  });

  test('cluster date range', () {
    final now = DateTime(2026, 12, 18);
    GraphCluster c(DateTime a, DateTime b) => GraphCluster(id: 'x', label: 'x', photoIds: const ['a'], hub: Offset.zero, start: a, end: b);
    expect(c(DateTime(2026, 11, 2), DateTime(2026, 12, 1)).dateRange(now), 'nov – dec');
    expect(c(DateTime(2026, 12, 2), DateTime(2026, 12, 9)).dateRange(now), 'dec');
    expect(c(DateTime(2025, 11, 2), DateTime(2026, 1, 9)).dateRange(now), 'nov 2025 – jan 2026');
  });

  testWidgets('graph layout; tapping a cluster shows its card; open cluster lists its photos', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const PhloxApp()));
    final g = (await tester.runAsync(() => container.read(graphProvider.future)))!;
    final photos = container.read(photosProvider).value!;
    await tester.pumpAndSettle();

    // The sample graph: every photo once, clusters oldest first, photos spread apart.
    expect(g.nodes.map((n) => n.photoId).toSet().length, photos.length);
    expect(g.nodes.length, photos.length);
    // Every link joins two real nodes.
    final ids = {...g.nodes.map((n) => n.photoId), ...g.clusters.map((c) => PhotoGraph.hubId(c.id))};
    for (final l in g.links) {
      expect(ids, containsAll([l.a, l.b]));
    }
    for (var i = 1; i < g.clusters.length; i++) {
      final a = g.clusters[i - 1].photoIds;
      final b = g.clusters[i].photoIds;
      DateTime mid(List<String> ids) => photos.firstWhere((p) => p.id == ids[ids.length ~/ 2]).takenAt;
      expect(mid(a).isAfter(mid(b)), isFalse, reason: 'thread runs oldest to newest');
    }
    expect(g.clusterOf('p16.jpg')?.label, 'the sea');
    expect(g.clusterOf('p56.jpg'), isNull);

    final sea = g.clusters.firstWhere((c) => c.label == 'the sea');
    final graphView = find.byType(GraphView);
    final state = tester.state<GraphViewState>(graphView);
    final home = state.hubOnScreen(sea.id)!;
    final view = Offset.zero & tester.getSize(graphView);

    // Dragging past the edge stretches: the graph follows the finger less
    // and less, then springs back on release.
    final finger = await tester.startGesture(tester.getTopLeft(graphView) + const Offset(4, 4));
    for (var k = 0; k < 30; k++) {
      await finger.moveBy(const Offset(-100, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final stretched = state.hubOnScreen(sea.id)!.dx;
    final moved = home.dx - stretched;
    expect(moved, greaterThan(100), reason: 'it still follows the finger');
    expect(moved, lessThan(3000 * 0.6), reason: 'but less than the finger moved');
    await finger.up();
    await tester.pumpAndSettle();
    final settled = state.hubOnScreen(sea.id)!.dx;
    expect(home.dx - settled, lessThan(moved), reason: 'springs back after letting go');

    // A huge drag from an empty corner stops before the clusters leave.
    await tester.dragFrom(tester.getTopLeft(graphView) + const Offset(4, 4), const Offset(-5000, -5000));
    await tester.pumpAndSettle();
    expect(g.clusters.any((c) => view.contains(state.hubOnScreen(c.id)!)), isTrue, reason: 'some cluster is still on screen');
    expect((state.hubOnScreen(sea.id)! - home).distance, greaterThan(50));

    // The center button brings back the starting view.
    await tester.tap(find.byWidgetPredicate((w) => w is PhloxIcon && w.kind == PhloxIconKind.center));
    await tester.pumpAndSettle();
    expect((state.hubOnScreen(sea.id)! - home).distance, lessThan(2));

    // It opens zoomed in on the newest cluster, in view.
    final newest = g.clusters.last;
    final hub = state.hubOnScreen(newest.id)!;
    expect(view.deflate(20).contains(hub), isTrue);
    await tester.tapAt(tester.getTopLeft(graphView) + hub);
    await tester.pumpAndSettle();
    expect(find.text('Open cluster'), findsOneWidget);
    expect(find.textContaining('${newest.size} photos'), findsOneWidget);

    await tester.tap(find.text('Open cluster'));
    await tester.pumpAndSettle();
    expect(find.text(newest.label), findsWidgets);
    expect(find.bySemanticsLabel('photo'), findsNWidgets(newest.size));
    expect(tester.takeException(), isNull);
  });
}
