import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/phlox_colors.dart';
import '../../core/theme/phlox_theme.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../library/library_tab.dart';
import '../library/trash_flow.dart';
import '../photos/photo_set_page.dart';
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

  Future<void> _trashPicked() async {
    final gone = await trashPhotos(context, ref, ref.read(gridPickedPhotosProvider));
    if (mounted && gone.isNotEmpty) ref.read(gridPickProvider.notifier).stop();
  }

  @override
  Widget build(BuildContext context) {
    // The graph is always dark, whatever the phone's setting, so the whole
    // screen (tab bar included) goes dark while it's showing.
    final onGraph = _tab == 0 && ref.watch(photosViewProvider) == PhotosView.graph;
    final phoneDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final theme = (onGraph || phoneDark) ? PhloxTheme.dark() : PhloxTheme.light();
    final dark = theme.brightness == Brightness.dark;
    final picking = _tab == 0 && ref.watch(gridPickProvider) != null;

    return AnimatedTheme(
      data: theme,
      duration: const Duration(milliseconds: 220),
      child: Builder(builder: (context) {
        final c = PhloxColors.of(context);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarContrastEnforced: false,
          ),
          // Back while picking stops picking.
          child: PopScope(
          canPop: !picking,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) ref.read(gridPickProvider.notifier).stop();
          },
          child: Scaffold(
            backgroundColor: c.background,
            body: IndexedStack(
              index: _tab,
              children: const [PhotosTab(), SearchTab(), LibraryTab()],
            ),
            bottomNavigationBar: picking
                ? TrashBar(count: ref.watch(gridPickedPhotosProvider).length, onTrash: _trashPicked)
                : PhloxTabBar(
                    labels: const ['photos', 'search', 'library'],
                    selected: _tab,
                    onSelect: (i) => setState(() => _tab = i),
                  ),
          ),
          ),
        );
      }),
    );
  }
}

