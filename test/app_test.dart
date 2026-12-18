import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thread/app.dart';

void main() {
  testWidgets('opens on the graph, switches to the grid and between tabs', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: ThreadApp()));
    await tester.pump();
    expect(find.text('photos'), findsWidgets);
    expect(find.text('content · time'), findsOneWidget);

    await tester.tap(find.text('grid'));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    expect(find.text('backing up · 31 of 43'), findsOneWidget);
    // At least the newest month header shows (the sample library has 14 photos there).
    expect(find.text('14'), findsOneWidget);

    await tester.tap(find.text('library'));
    await tester.pumpAndSettle();
    expect(find.text('albums'), findsOneWidget);
    expect(find.text('on this phone only'), findsOneWidget);

    await tester.tap(find.text('search'));
    await tester.pumpAndSettle();
    expect(find.text('describe a photo'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.byType(Scaffold), findsOneWidget);
  });
}
