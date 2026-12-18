import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thread/app.dart';
import 'package:thread/data/graph_models.dart';
import 'package:thread/data/providers.dart';
import 'package:thread/data/sample/sample_graph.dart';

void main() {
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
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const ThreadApp()));
    final g = (await tester.runAsync(() => container.read(graphProvider.future)))!;
    final photos = container.read(photosProvider).value!;
    await tester.pumpAndSettle();

    // The sample graph: every photo once, clusters oldest first, photos spread apart.
    expect(g.nodes.map((n) => n.photoId).toSet().length, photos.length);
    expect(g.nodes.length, photos.length);
    for (var i = 1; i < g.clusters.length; i++) {
      final a = g.clusters[i - 1].photoIds;
      final b = g.clusters[i].photoIds;
      DateTime mid(List<String> ids) => photos.firstWhere((p) => p.id == ids[ids.length ~/ 2]).takenAt;
      expect(mid(a).isAfter(mid(b)), isFalse, reason: 'thread runs oldest to newest');
    }
    for (final c in g.clusters) {
      final pts = g.nodes.where((n) => n.clusterId == c.id).map((n) => n.position).toList();
      for (var i = 0; i < pts.length; i++) {
        for (var j = i + 1; j < pts.length; j++) {
          expect((pts[i] - pts[j]).distance, greaterThanOrEqualTo(SampleGraph.minGap - 0.01));
        }
      }
    }
    expect(g.clusterOf('p16.jpg')?.label, 'the sea');
    expect(g.clusterOf('p56.jpg'), isNull);

    final viewer = find.byType(InteractiveViewer);
    final m = tester.widget<InteractiveViewer>(viewer).transformationController!.value;
    final sea = g.clusters.firstWhere((c) => c.label == 'the sea');
    await tester.tapAt(tester.getTopLeft(viewer) + MatrixUtils.transformPoint(m, sea.hub));
    await tester.pumpAndSettle();
    expect(find.text('Open cluster'), findsOneWidget);
    expect(find.textContaining('${sea.size} photos'), findsOneWidget);

    await tester.tap(find.text('Open cluster'));
    await tester.pumpAndSettle();
    expect(find.text('the sea'), findsWidgets);
    expect(find.bySemanticsLabel('photo'), findsNWidgets(sea.size));
    expect(tester.takeException(), isNull);
  });
}
