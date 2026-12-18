import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thread/app.dart';
import 'package:thread/data/providers.dart';
import 'package:thread/features/photos/photos_tab.dart';
import 'package:thread/features/viewer/photo_viewer.dart';

void main() {
  test('viewer date', () {
    final now = DateTime(2026, 12, 18);
    expect(viewerDate(DateTime(2026, 12, 16, 14, 2), now), 'wed 16 dec · 14:02');
    expect(viewerDate(DateTime(2025, 7, 4, 9, 5), now), 'fri 4 jul 2025 · 09:05');
  });

  testWidgets('tapping a photo opens the viewer; favorite toggles; back returns', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(photosViewProvider.notifier).show(PhotosView.grid);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const ThreadApp()));
    final photos = (await tester.runAsync(() => container.read(photosProvider.future)))!;
    await tester.pumpAndSettle();

    // The newest photo is the first tile.
    await tester.tap(find.bySemanticsLabel('photo').first);
    await tester.pumpAndSettle();
    expect(find.text('favorite'), findsOneWidget);
    expect(find.text(photos.first.detailsLine), findsOneWidget);

    await tester.tap(find.text('favorite'));
    await tester.pump();
    expect(container.read(favoritesProvider), contains(photos.first.id));

    await tester.tap(find.bySemanticsLabel('back'));
    await tester.pumpAndSettle();
    expect(find.text('favorite'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
