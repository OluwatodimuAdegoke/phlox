import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phlox/app.dart';
import 'package:phlox/data/settings/settings.dart';
import 'package:phlox/features/graph/graph_view.dart';
import 'package:phlox/features/photos/photo_grid.dart';
import 'package:phlox/features/photos/photos_tab.dart';

void main() {
  test('the graph switch is saved, and on by default', () {
    expect(const AppSettings().graphOn, isTrue);
    final off = AppSettings.fromJson(const AppSettings(graphOn: false).toJson());
    expect(off.graphOn, isFalse);

    // Off wins over the last view; back on, the last view returns.
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(settingsProvider.notifier).update((s) => s.copyWith(graphOn: false, photosView: 'graph'));
    expect(container.read(photosViewProvider), PhotosView.grid);
    container.read(settingsProvider.notifier).update((s) => s.copyWith(graphOn: true));
    expect(container.read(photosViewProvider), PhotosView.graph);
  });

  testWidgets('graph off: photos is the grid only, with no graph | grid switch', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(settingsProvider.notifier).update((s) => s.copyWith(graphOn: false));
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const PhloxApp()));
    await tester.pumpAndSettle();

    expect(container.read(photosViewProvider), PhotosView.grid);
    expect(find.byType(PhotoGrid), findsOneWidget);
    expect(find.byType(GraphView), findsNothing);
    expect(find.text('graph'), findsNothing);
    // Let the grid's picture fade-ins and retries finish.
    await tester.pump(const Duration(minutes: 2));

  });
}
