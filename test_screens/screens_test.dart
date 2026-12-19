// Renders screens to PNGs for checking against the design canvas.
// Run: flutter test test_screens --update-goldens
// Output: test_screens/out/*.png (gitignored)
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thread/app.dart';
import 'package:thread/core/theme/thread_theme.dart';
import 'package:thread/core/widgets/thread_widgets.dart';
import 'package:thread/data/settings/settings.dart';
import 'package:thread/features/setup/setup_flow.dart';
import 'package:thread/data/models.dart';
import 'package:thread/data/sample/sample_library.dart';
import 'package:thread/data/providers.dart';
import 'package:thread/features/graph/graph_view.dart';
import 'package:thread/features/photos/photos_tab.dart';
import 'package:thread/features/viewer/photo_viewer.dart';

Future<void> loadFonts() async {
  for (final (family, file) in [('Geist', 'assets/fonts/Geist.ttf'), ('GeistMono', 'assets/fonts/GeistMono.ttf')]) {
    final bytes = File(file).readAsBytesSync();
    await (FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
  }
}

Future<void> shoot(WidgetTester tester, String name, {required Brightness brightness, required PhotosView view, int? openPhoto, String? selectCluster, bool zoomIn = false, bool openIt = false, String? tab, String? search, String? open}) async {
  tester.view.physicalSize = const Size(1170, 2532); // 390 x 844 at 3x
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

  imageCache..clear()..clearLiveImages();
  final container = ProviderContainer();
  addTearDown(container.dispose);
  container.read(photosViewProvider.notifier).show(view);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const ThreadApp()));
  final photos = await tester.runAsync(() => container.read(photosProvider.future));
  await tester.runAsync(() async {
    for (final p in photos!) {
      await precacheImage(p.image, tester.element(find.byType(Scaffold)));
    }
  });
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
  }
  if (selectCluster != null) {
    final g = (await tester.runAsync(() => container.read(graphProvider.future)))!;
    final c = g.clusters.firstWhere((c) => c.label == selectCluster);
    final graphView = find.byType(GraphView);
    // ignore: invalid_use_of_visible_for_testing_member
    await tester.tapAt(tester.getTopLeft(graphView) + tester.state<GraphViewState>(graphView).hubOnScreen(c.id)!);
    await tester.pumpAndSettle();
    if (zoomIn) await tester.tap(find.text('Zoom in'));
    if (openIt) await tester.tap(find.text('Open cluster'));
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 150)));
      await tester.pumpAndSettle();
    }
  }
  if (tab != null) {
    await tester.tap(find.text(tab));
    await tester.pumpAndSettle();
  }
  if (open == 'backup') {
    await tester.tap(find.text('backing up · 31 of 43'));
  } else if (open == 'trash' || open == 'trash confirm' || open == 'trash photo') {
    await tester.tap(find.text('library'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('trash'));
    await tester.pumpAndSettle();
    if (open == 'trash confirm') await tester.tap(find.text('empty trash'));
    if (open == 'trash photo') await tester.tap(find.bySemanticsLabel('photo').first);
  } else if (open == 'settings') {
    await tester.tap(find.byType(SettingsIcon));
  }
  if (open != null) {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
    }
  }
  if (search != null) {
    await tester.enterText(find.byType(TextField), search);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    FocusManager.instance.primaryFocus?.unfocus();
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
    }
  }
  if (openPhoto != null) {
    openViewer(tester.element(find.byType(Scaffold).first), photos![openPhoto], photos);
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
    }
  }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
}

Future<void> shootSetup(WidgetTester tester, String name, int step) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      storeProvider.overrideWithValue(MemoryStore()),
      // By the folders step, photo access was given.
      phoneMediaProvider.overrideWithValue(SampleMedia()..photos = step == 3 ? MediaAccess.all : MediaAccess.no),
    ],
    child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThreadTheme.light(), home: SetupFlow(startAt: step)),
  ));
  await tester.pumpAndSettle();
  if (step == 0) {
    await tester.enterText(find.byType(TextField).at(0), 'http://photos.local:2283');
    await tester.enterText(find.byType(TextField).at(1), 'http://photos:2283');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.tap(find.text('test both'));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
      await tester.pumpAndSettle();
    }
  }
  if (step == 2) {
    await tester.tap(find.text('allow').first);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
  }
  // Folder list loads after a moment.
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pumpAndSettle();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
}

void main() {
  setUpAll(loadFonts);
  testWidgets('grid light', (t) => shoot(t, 'grid_light', brightness: Brightness.light, view: PhotosView.grid));
  testWidgets('grid dark', (t) => shoot(t, 'grid_dark', brightness: Brightness.dark, view: PhotosView.grid));
  testWidgets('viewer light', (t) => shoot(t, 'viewer_light', brightness: Brightness.light, view: PhotosView.grid, openPhoto: 2));
  testWidgets('viewer dark', (t) => shoot(t, 'viewer_dark', brightness: Brightness.dark, view: PhotosView.grid, openPhoto: 2));
  testWidgets('graph only', (t) => shoot(t, 'graph', brightness: Brightness.light, view: PhotosView.graph));
  testWidgets('graph selected', (t) => shoot(t, 'graph_selected', brightness: Brightness.light, view: PhotosView.graph, selectCluster: 'hills & trails'));
  testWidgets('graph zoomed', (t) => shoot(t, 'graph_zoomed', brightness: Brightness.light, view: PhotosView.graph, selectCluster: 'hills & trails', zoomIn: true));
  testWidgets('library light', (t) => shoot(t, 'library_light', brightness: Brightness.light, view: PhotosView.grid, tab: 'library'));
  testWidgets('library dark', (t) => shoot(t, 'library_dark', brightness: Brightness.dark, view: PhotosView.grid, tab: 'library'));
  testWidgets('search light', (t) => shoot(t, 'search_light', brightness: Brightness.light, view: PhotosView.grid, tab: 'search', search: 'sunset over water'));
  testWidgets('search dark', (t) => shoot(t, 'search_dark', brightness: Brightness.dark, view: PhotosView.grid, tab: 'search', search: 'sunset over water'));
  testWidgets('backup light', (t) => shoot(t, 'backup_light', brightness: Brightness.light, view: PhotosView.grid, open: 'backup'));
  testWidgets('backup dark', (t) => shoot(t, 'backup_dark', brightness: Brightness.dark, view: PhotosView.grid, open: 'backup'));
  testWidgets('settings light', (t) => shoot(t, 'settings_light', brightness: Brightness.light, view: PhotosView.grid, open: 'settings'));
  testWidgets('settings dark', (t) => shoot(t, 'settings_dark', brightness: Brightness.dark, view: PhotosView.grid, open: 'settings'));
  testWidgets('setup server', (t) => shootSetup(t, 'setup_1', 0));
  testWidgets('setup sign in', (t) => shootSetup(t, 'setup_2', 1));
  testWidgets('setup permissions', (t) => shootSetup(t, 'setup_3', 2));
  testWidgets('setup folders', (t) => shootSetup(t, 'setup_4', 3));
  testWidgets('trash', (t) => shoot(t, 'trash', brightness: Brightness.light, view: PhotosView.grid, open: 'trash'));
  testWidgets('trash confirm', (t) => shoot(t, 'trash_confirm', brightness: Brightness.light, view: PhotosView.grid, open: 'trash confirm'));
  testWidgets('trash photo', (t) => shoot(t, 'trash_photo', brightness: Brightness.light, view: PhotosView.grid, open: 'trash photo'));
  testWidgets('cluster page', (t) => shoot(t, 'cluster_page', brightness: Brightness.light, view: PhotosView.graph, selectCluster: 'the sea', openIt: true));
}
