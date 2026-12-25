import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phlox/core/theme/phlox_theme.dart';
import 'package:phlox/data/models.dart';
import 'package:phlox/data/providers.dart';
import 'package:phlox/data/sample/sample_collections.dart';
import 'package:phlox/data/settings/settings.dart';
import 'package:phlox/features/library/trash_page.dart';
import 'package:phlox/features/photos/photo_set_page.dart';

// A 1×1 png.
final _pixel = MemoryImage(base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='));

Photo _photo(String id, {bool backedUp = true}) =>
    Photo(id: id, image: _pixel, width: 4, height: 3, takenAt: DateTime(2026, 12, 1), backedUp: backedUp);

/// Records what was trashed; "b" also has a copy on the phone.
class _Fake extends SampleCollections {
  final trashed = <String>{};
  final phoneTrashed = <String>[];
  bool serverDown = false;

  @override
  Future<void> trash(Set<String> ids) async {
    if (serverDown) throw StateError("can't reach the server");
    trashed.addAll(ids);
  }

  @override
  Future<Set<String>> withPhoneCopy(List<Photo> photos) async => {for (final p in photos) if (p.id == 'b' || !p.backedUp) p.id};

  @override
  Future<int> trashPhoneCopies(List<Photo> photos) async {
    phoneTrashed.addAll(photos.map((p) => p.id));
    return photos.length;
  }
}

Future<ProviderContainer> _open(WidgetTester tester, _Fake fake, List<Photo> photos) async {
  final container = ProviderContainer(overrides: [collectionsSourceProvider.overrideWithValue(fake)]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(theme: PhloxTheme.light(), home: PhotoSetPage(title: 'beach', subtitle: '3 photos', photos: photos)),
  ));
  await tester.pump();
  return container;
}

void main() {
  testWidgets('pick photos in a cluster, trash them on the server and the phone', (tester) async {
    final fake = _Fake();
    await _open(tester, fake, [_photo('a'), _photo('b'), _photo('c')]);
    expect(find.bySemanticsLabel('photo'), findsNWidgets(3));

    await tester.tap(find.text('select'));
    await tester.pump();
    expect(find.text('0 of 3 picked'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('photo').at(0));
    await tester.tap(find.bySemanticsLabel('photo').at(1));
    await tester.pump();
    expect(find.text('2 of 3 picked'), findsOneWidget);

    await tester.tap(find.text('move 2 to trash'));
    await tester.pumpAndSettle();
    expect(find.text('move 2 photos to trash?'), findsOneWidget);
    expect(find.text('trash on the server only'), findsOneWidget);
    await tester.tap(find.text('trash on the server and the phone'));
    await tester.pumpAndSettle();

    expect(fake.trashed, {'a', 'b'});
    expect(fake.phoneTrashed, ['b']);
    // Gone from the page at once, and back to the title line.
    expect(find.bySemanticsLabel('photo'), findsOneWidget);
    expect(find.text('3 photos'), findsOneWidget);
    expect(find.textContaining('moved to trash'), findsOneWidget);
  });

  testWidgets('no phone copies: one plain choice; all / none; back stops picking', (tester) async {
    final fake = _Fake();
    await _open(tester, fake, [_photo('a'), _photo('c')]);
    await tester.longPress(find.bySemanticsLabel('photo').first);
    await tester.pump();
    expect(find.text('1 of 2 picked'), findsOneWidget);
    await tester.tap(find.text('all'));
    await tester.pump();
    expect(find.text('2 of 2 picked'), findsOneWidget);
    await tester.tap(find.text('none'));
    await tester.pump();
    expect(find.text('pick photos to move to trash'), findsOneWidget);

    await tester.tap(find.text('all'));
    await tester.pump();
    await tester.tap(find.text('move 2 to trash'));
    await tester.pumpAndSettle();
    expect(find.text('trash on the server and the phone'), findsNothing);
    await tester.tap(find.text('move to trash'));
    await tester.pumpAndSettle();
    expect(fake.trashed, {'a', 'c'});
    expect(find.text('nothing here yet'), findsOneWidget);
  });

  testWidgets('a photo trashed elsewhere (the viewer) leaves an open album at once', (tester) async {
    final container = await _open(tester, _Fake(), [_photo('a'), _photo('c')]);
    container.read(removedNowProvider.notifier).add({'a'});
    await tester.pump();
    expect(find.bySemanticsLabel('photo'), findsOneWidget);

    await tester.tap(find.text('select'));
    await tester.pump();
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    await nav.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('select'), findsOneWidget);
  });

  testWidgets('one photo not on the phone still asks, and says so', (tester) async {
    final fake = _Fake();
    await _open(tester, fake, [_photo('a'), _photo('c')]);
    await tester.longPress(find.bySemanticsLabel('photo').first);
    await tester.pump();
    await tester.tap(find.text('move 1 to trash'));
    await tester.pumpAndSettle();
    expect(find.text('move this photo to trash?'), findsOneWidget);
    expect(find.textContaining('not on this phone'), findsOneWidget);
    expect(fake.trashed, isEmpty);
    await tester.tap(find.text('move to trash'));
    await tester.pumpAndSettle();
    expect(fake.trashed, {'a'});
  });

  testWidgets("server down: the phone copy still goes, and the note says so", (tester) async {
    final fake = _Fake()..serverDown = true;
    await _open(tester, fake, [_photo('a'), _photo('b')]);
    await tester.longPress(find.bySemanticsLabel('photo').at(1));
    await tester.pump();
    await tester.tap(find.text('move 1 to trash'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('trash on the server and the phone'));
    await tester.pumpAndSettle();

    expect(fake.phoneTrashed, ['b']);
    expect(fake.trashed, isEmpty);
    // Back on the page: the server still has it. (Counted by widget: the
    // note covers one tile in the semantics tree.)
    expect(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'photo'), findsNWidgets(2));
    expect(find.textContaining('phone copy is in its recycle bin'), findsOneWidget);
    expect(find.textContaining('so it stays there'), findsOneWidget);
  });

  testWidgets('restored, then trashed again: back in the trash list', (tester) async {
    final fake = _Fake();
    final container = await _open(tester, fake, [_photo('a'), _photo('c')]);
    // Restored earlier this session: the trash list had left it out.
    container.read(trashGoneProvider.notifier).state = {'a'};
    await tester.longPress(find.bySemanticsLabel('photo').first);
    await tester.pump();
    await tester.tap(find.text('move 1 to trash'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('move to trash'));
    await tester.pumpAndSettle();
    expect(fake.trashed, {'a'});
    expect(container.read(trashGoneProvider), isEmpty);
  });

  test("the trash's days come from the server and are kept for when it's out of reach", () async {
    expect(deletedAfter(30), 'deleted for good after 30 days');
    expect(deletedAfter(1), 'deleted for good after 1 day');
    expect(deletedAfter(null), isNull);
    expect(deletedAfter(0), isNull);

    final store = MemoryStore();
    final online = ProviderContainer(overrides: [storeProvider.overrideWithValue(store), serverTrashDaysProvider.overrideWith((ref) async => 7)]);
    final sub = online.listen(trashDaysProvider, (_, _) {});
    await online.read(serverTrashDaysProvider.future);
    expect(online.read(trashDaysProvider), 7);
    sub.close();
    online.dispose();

    final offline = ProviderContainer(overrides: [storeProvider.overrideWithValue(store), serverTrashDaysProvider.overrideWith((ref) async => null)]);
    addTearDown(offline.dispose);
    expect(offline.read(trashDaysProvider), 7);
  });
}
