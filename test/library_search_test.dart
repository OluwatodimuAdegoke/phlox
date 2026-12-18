import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thread/app.dart';
import 'package:thread/core/widgets/thread_widgets.dart';
import 'package:thread/data/models.dart';
import 'package:thread/data/providers.dart';
import 'package:thread/data/sample/sample_search.dart';

Photo _photo(String id, DateTime at) => Photo(id: id, image: const AssetImage('x'), width: 4, height: 3, takenAt: at);

void main() {
  test('sample search: closest group first, filters by date and type', () async {
    final now = DateTime(2026, 12, 18);
    final photos = [
      _photo('p16.jpg', DateTime(2026, 12, 2)), // the sea
      _photo('p269.jpg', DateTime(2026, 6, 2)), // the sea
      _photo('p166.jpg', DateTime(2026, 12, 3)), // hills & trails
      _photo('p0.jpg', DateTime(2026, 12, 4)), // desk
    ];
    final s = SampleSearch(now: now);
    expect((await s.search('sunset over water', const SearchFilters(), photos)).map((p) => p.id), ['p16.jpg', 'p269.jpg']);
    expect((await s.search('trail by the sea', const SearchFilters(), photos)).map((p) => p.id).toSet(), {'p16.jpg', 'p269.jpg', 'p166.jpg'});
    expect((await s.search('water', const SearchFilters(when: SearchWhen.thisMonth), photos)).map((p) => p.id), ['p16.jpg']);
    expect(await s.search('water', const SearchFilters(type: SearchType.videos), photos), isEmpty);
    expect(await s.search('qwerty', const SearchFilters(), photos), isEmpty);
  });

  testWidgets('library lists albums and smart lists; search finds photos', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const ThreadApp()));
    await tester.runAsync(() => container.read(collectionsProvider.future));
    await tester.pumpAndSettle();

    await tester.tap(find.text('library'));
    await tester.pumpAndSettle();
    expect(find.text('summer trails'), findsOneWidget);
    expect(find.text('9 photos'), findsOneWidget);
    expect(find.text('not backed up yet'), findsOneWidget);
    expect(find.bySemanticsLabel('on this phone only, 12'), findsOneWidget);

    // Favorites opens a page of its photos; back returns.
    final favorites = container.read(favoritesProvider).length;
    await tester.tap(find.text('favorites'));
    await tester.pumpAndSettle();
    expect(find.text('$favorites photos'), findsOneWidget);
    expect(find.bySemanticsLabel('photo'), findsNWidgets(favorites));
    await tester.tap(find.bySemanticsLabel('back'));
    await tester.pumpAndSettle();

    // An empty list says so.
    await tester.tap(find.text('archive'));
    await tester.pumpAndSettle();
    expect(find.text('nothing archived'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('back'));
    await tester.pumpAndSettle();

    // Trash: restore one from the viewer, then empty the rest.
    await tester.tap(find.text('trash'));
    await tester.pumpAndSettle();
    expect(find.text('3 photos · deleted for good after 30 days'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('photo').first);
    await tester.pumpAndSettle();
    expect(find.text('favorite'), findsNothing);
    await tester.tap(find.text('restore'));
    await tester.pumpAndSettle();
    expect(find.text('2 photos · deleted for good after 30 days'), findsOneWidget);
    await tester.tap(find.text('empty trash'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Delete 2 photos for good?'), findsOneWidget);
    await tester.tap(find.text('empty trash').last);
    await tester.pumpAndSettle();
    expect(find.text('trash is empty'), findsOneWidget);
    expect(find.text('empty trash'), findsNothing);
    await tester.tap(find.byWidgetPredicate((w) => w is ThreadIcon && w.kind == ThreadIconKind.back));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('trash, 0'), findsOneWidget);

    // Search.
    await tester.tap(find.text('search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'sunset over water');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('7 matches · closest first'), findsOneWidget);
    expect(container.read(recentSearchesProvider).first, 'sunset over water');

    // Clear, then search again from recent.
    await tester.tap(find.byWidgetPredicate((w) => w is ThreadIcon && w.kind == ThreadIconKind.close));
    await tester.pumpAndSettle();
    expect(find.textContaining('matches'), findsNothing);
    await tester.tap(find.bySemanticsLabel('search mountains again'));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('9 matches · closest first'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
