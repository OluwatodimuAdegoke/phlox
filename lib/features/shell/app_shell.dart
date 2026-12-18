import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/thread_colors.dart';
import '../../core/theme/thread_theme.dart';
import '../../core/widgets/thread_widgets.dart';
import '../library/library_tab.dart';
import '../photos/photos_tab.dart';
import '../search/search_tab.dart';

/// The three tabs. Taps only, no swiping between tabs.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    // The graph is always dark, whatever the phone's setting, so the whole
    // screen (tab bar included) goes dark while it's showing.
    final onGraph = _tab == 0 && ref.watch(photosViewProvider) == PhotosView.graph;
    final phoneDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final theme = (onGraph || phoneDark) ? ThreadTheme.dark() : ThreadTheme.light();
    final dark = theme.brightness == Brightness.dark;

    return AnimatedTheme(
      data: theme,
      duration: const Duration(milliseconds: 220),
      child: Builder(builder: (context) {
        final c = ThreadColors.of(context);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarContrastEnforced: false,
          ),
          child: Scaffold(
            backgroundColor: c.background,
            body: IndexedStack(
              index: _tab,
              children: const [PhotosTab(), SearchTab(), LibraryTab()],
            ),
            bottomNavigationBar: ThreadTabBar(
              labels: const ['photos', 'search', 'library'],
              selected: _tab,
              onSelect: (i) => setState(() => _tab = i),
            ),
          ),
        );
      }),
    );
  }
}

/// Simple stand-in for screens built later in phase 1.
class ComingLater extends StatelessWidget {
  const ComingLater({super.key, required this.title, required this.note});

  final String title;
  final String note;

  @override
  Widget build(BuildContext context) {
    final c = ThreadColors.of(context);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PageTitle(title),
            Expanded(child: Center(child: Text(note, style: ThreadText.mono(12, color: c.muted)))),
          ],
        ),
      ),
    );
  }
}
