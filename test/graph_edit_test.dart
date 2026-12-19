import 'package:flutter/material.dart' show SnackBar, TextField;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phlox/app.dart';
import 'package:phlox/core/icons/tabler_icons.dart';
import 'package:phlox/data/providers.dart';
import 'package:phlox/features/graph/cluster_icons.dart';
import 'package:phlox/features/graph/graph_view.dart';

// Its own file: after another test that opens the app, the sample library
// doesn't load again in the same run.
void main() {
  testWidgets("edit a cluster: change its icon; remove it, then undo", (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const PhloxApp()));
    final g = (await tester.runAsync(() => container.read(graphProvider.future)))!;
    await tester.pumpAndSettle();
    final graphView = find.byType(GraphView);
    final state = tester.state<GraphViewState>(graphView);
    final newest = g.clusters.last;
    expect(autoIconName(newest), isNot('sun'));

    Future<void> openEdit() async {
      await tester.tapAt(tester.getTopLeft(graphView) + state.hubOnScreen(newest.id)!);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
    }

    await openEdit();
    await tester.tap(find.text('change icon'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'sun');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('sun'));
    await tester.pumpAndSettle();
    var now = container.read(graphProvider).value!;
    expect(now.clusters.last.icon, 'ti:sun');
    expect(iconsOf(now)[newest.id], isA<GlyphIcon>().having((i) => i.code, 'code', tablerIcons['sun']));

    await openEdit();
    await tester.tap(find.text('remove cluster'));
    // Not pumpAndSettle: the graph settling takes longer than the note shows.
    for (var k = 0; k < 6; k++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    now = container.read(graphProvider).value!;
    expect(now.clusters.map((c) => c.id), isNot(contains(newest.id)));
    expect(now.nodes.length, g.nodes.length, reason: 'its photos stay');
    expect(find.text('cluster removed'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing, reason: 'no white bar over the graph');
    await tester.tap(find.text('undo'));
    await tester.pumpAndSettle();
    expect(container.read(graphProvider).value!.clusters.map((c) => c.id), contains(newest.id));
    expect(tester.takeException(), isNull);
  });
}
