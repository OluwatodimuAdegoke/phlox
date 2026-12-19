import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phlox/app.dart';
import 'package:phlox/core/widgets/phlox_widgets.dart';
import 'package:phlox/data/models.dart';
import 'package:phlox/data/providers.dart';
import 'package:phlox/data/sample/sample_library.dart';
import 'package:phlox/data/settings/settings.dart';
import 'package:phlox/features/photos/photos_tab.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 500)));
    // Sample server delays run on the test's own clock.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
  }
}

void main() {
  test('settings survive a restart', () {
    final store = MemoryStore();
    final a = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
    expect(a.read(settingsProvider).setupDone, isFalse);
    expect(a.read(photosViewProvider), PhotosView.graph);
    a.read(photosViewProvider.notifier).show(PhotosView.grid);
    a.read(settingsProvider.notifier).update((s) => s.copyWith(wifiOnly: false, foldersOn: {'screenshots'}));
    a.dispose();

    final b = ProviderContainer(overrides: [storeProvider.overrideWithValue(store)]);
    expect(b.read(photosViewProvider), PhotosView.grid);
    expect(b.read(settingsProvider).wifiOnly, isFalse);
    expect(b.read(settingsProvider).foldersOn, {'screenshots'});
    b.dispose();

    // Until folders are chosen, only the camera backs up; switching one on
    // keeps the camera.
    const camera = BackupFolder(id: 'c', name: 'camera', count: 1, camera: true), shots = BackupFolder(id: 's', name: 'screenshots', count: 1);
    const fresh = AppSettings();
    expect(fresh.backsUp(camera), isTrue);
    expect(fresh.backsUp(shots), isFalse);
    final more = fresh.withFolder([camera, shots], shots, true);
    expect(more.foldersOn, {'c', 's'});
    expect(more.withFolder([camera, shots], camera, false).foldersOn, {'s'});

    // Unreadable or partial saved settings fall back to defaults.
    expect(AppSettings.fromJson(jsonDecode('{"wifiOnly": "yes", "foldersOff": [1, "x"]}') as Map<String, dynamic>).wifiOnly, isTrue);
  });

  testWidgets('setup walks through four steps, then opens the app', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final store = MemoryStore();
    await tester.pumpWidget(ProviderScope(overrides: [storeProvider.overrideWithValue(store)], child: const PhloxApp()));
    await tester.pumpAndSettle();

    expect(find.text('connect to your server'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'http://photos.local:2283');
    await tester.enterText(find.byType(TextField).at(1), 'http://photos:2283');
    await tester.tap(find.text('test both'));
    await settle(tester);
    expect(find.text('home · immich 3.4.2 · 12 ms'), findsOneWidget);
    // Changing an address clears the old result; continue tests by itself.
    await tester.enterText(find.byType(TextField).at(1), '100.100.1.20:2283');
    await tester.pump();
    expect(find.text('home · immich 3.4.2 · 12 ms'), findsNothing);
    await tester.tap(find.text('continue'));
    await settle(tester);

    expect(find.text('sign in to immich'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'nope');
    await tester.tap(find.text('sign in').last);
    await settle(tester);
    expect(find.textContaining('doesn\'t look right'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'me@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'secret');
    await tester.tap(find.text('sign in').last);
    await settle(tester);

    expect(find.text('let phlox back up'), findsOneWidget);
    // Continue waits for photo access.
    await tester.tap(find.text('continue'));
    await settle(tester);
    expect(find.text('let phlox back up'), findsOneWidget);
    await tester.tap(find.text('allow').first);
    await settle(tester);
    expect(find.text('allowed'), findsOneWidget);
    await tester.tap(find.text('continue'));
    await settle(tester);

    // The phone's folders: only the camera is on to start.
    expect(find.text('pick folders to back up'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is PhloxSwitch && w.label == 'back up whatsapp images'), findsOneWidget);
    bool on(String name) => tester.widget<PhloxSwitch>(find.byWidgetPredicate((w) => w is PhloxSwitch && w.label == 'back up $name')).value;
    expect(on('camera'), isTrue);
    expect(on('screenshots'), isFalse);
    await tester.tap(find.byWidgetPredicate((w) => w is PhloxSwitch && w.label == 'back up screenshots'));
    await tester.pumpAndSettle();
    expect(on('screenshots'), isTrue);
    await tester.tap(find.text('start backup'));
    await settle(tester);
    expect(find.text('content · time'), findsOneWidget); // on the graph
    final saved = jsonDecode(store.getString('settings')!) as Map<String, dynamic>;
    expect(saved['setupDone'], isTrue);
    expect(saved['homeAddress'], 'http://photos.local:2283');
    expect(saved['foldersOn'], unorderedEquals(['camera', 'screenshots']));
  });

  testWidgets('backup screen: retry, pause; settings: toggle, sign out', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const PhloxApp()));
    await settle(tester);

    await tester.tap(find.text('backing up · 31 of 43'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 failed', findRichText: true), findsOneWidget);
    await tester.tap(find.text('retry'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 failed', findRichText: true), findsNothing);
    expect(find.text('11 photos'), findsOneWidget);
    await tester.tap(find.text('pause backup'));
    await tester.pumpAndSettle();
    expect(container.read(backupStatusProvider).running, isFalse);
    await tester.tap(find.byWidgetPredicate((w) => w is PhloxIcon && w.kind == PhloxIconKind.back));
    await tester.pumpAndSettle();
    expect(find.text('paused · 31 of 43'), findsOneWidget);

    await tester.tap(find.byType(SettingsIcon));
    await settle(tester);
    // Sections start closed, each with a short summary; tap to open.
    expect(find.text('connected at home · immich 3.4.2 · 12 ms'), findsNothing);
    expect(find.text('you@example.com'), findsOneWidget, reason: 'the account summary');
    for (final section in ['account', 'sharing', 'backup', 'server']) {
      await tester.tap(find.text(section));
      await tester.pumpAndSettle();
    }
    expect(find.text('connected at home · immich 3.4.2 · 12 ms'), findsOneWidget);
    await tester.tap(find.byWidgetPredicate((w) => w is PhloxSwitch && w.label == 'only while charging'));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).chargingOnly, isTrue);
    expect(container.read(settingsProvider).shareWithoutLocation, isTrue, reason: 'on by default');
    final share = find.byWidgetPredicate((w) => w is PhloxSwitch && w.label == 'share without location');
    await tester.scrollUntilVisible(share, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(share);
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).shareWithoutLocation, isFalse);

    await tester.scrollUntilVisible(find.text('sign out'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('sign out').last);
    await tester.pumpAndSettle();
    expect(find.text('connect to your server'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('when the server ends the login, sign in again, then back to the photos', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final server = SampleServer()..sessionEnds = true;
    await tester.pumpWidget(ProviderScope(overrides: [serverSourceProvider.overrideWithValue(server)], child: const PhloxApp()));
    await settle(tester);
    expect(find.text('sign in to immich'), findsOneWidget);
    expect(find.textContaining("isn't signed in to your server"), findsOneWidget);
    // Wrong addresses can be fixed from here, then it comes back to sign in.
    await tester.tap(find.text('change server addresses'));
    await tester.pumpAndSettle();
    expect(find.text('connect to your server'), findsOneWidget);
    await tester.tap(find.text('continue'));
    await settle(tester);
    expect(find.text('sign in to immich'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'me@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'secret');
    await tester.tap(find.text('sign in').last);
    await settle(tester);
    expect(find.text('sign in to immich'), findsNothing);
    expect(find.byType(PhotosTab), findsOneWidget);
  });
}
