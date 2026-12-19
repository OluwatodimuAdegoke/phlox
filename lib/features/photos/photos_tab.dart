import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/phlox_colors.dart';
import '../../core/theme/phlox_theme.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../../data/providers.dart';
import '../../data/settings/settings.dart';
import '../graph/graph_view.dart';
import '../shell/tab_header.dart';
import '../viewer/photo_viewer.dart';
import 'photo_grid.dart';
import '../../core/widgets/pressable.dart';

enum PhotosView { graph, grid }

/// Which view the Photos tab shows: the graph the first time, then
/// whichever was used last (saved on the phone).
class PhotosViewNotifier extends Notifier<PhotosView> {
  @override
  /// With the graph turned off in Settings, always the grid.
  PhotosView build() {
    final (view, on) = ref.watch(settingsProvider.select((s) => (s.photosView, s.graphOn)));
    return !on || view == 'grid' ? PhotosView.grid : PhotosView.graph;
  }

  void show(PhotosView view) => ref.read(settingsProvider.notifier).update((s) => s.copyWith(photosView: view.name));
}

final photosViewProvider = NotifierProvider<PhotosViewNotifier, PhotosView>(PhotosViewNotifier.new);

class PhotosTab extends ConsumerWidget {
  const PhotosTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PhloxColors.of(context);
    final view = ref.watch(photosViewProvider);
    final graphOn = ref.watch(settingsProvider.select((s) => s.graphOn));
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TabHeader('photos'),
          // No graph: no graph | grid switch either.
          if (graphOn)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
            child: Row(
              children: [
                TextSegments(
                  labels: const ['graph', 'grid'],
                  selected: view.index,
                  onSelect: (i) => ref.read(photosViewProvider.notifier).show(PhotosView.values[i]),
                ),
                const Spacer(),
                // What the graph shows: content links, plus the time thread.
                if (view == PhotosView.graph)
                  Semantics(
                    button: true,
                    toggled: ref.watch(showThreadProvider),
                    label: 'show time thread',
                    excludeSemantics: true,
                    child: Pressable(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => ref.read(showThreadProvider.notifier).toggle(),
                      child: SizedBox(
                        height: 40,
                        child: Center(
                          child: Text(
                            ref.watch(showThreadProvider) ? 'content · time' : 'content',
                            style: PhloxText.mono(11, color: c.muted),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: switch (view) {
                PhotosView.grid => PhotoGrid(
                    key: const ValueKey('grid'),
                    onOpenPhoto: (photo, _) {
                      final all = ref.read(photosProvider).value;
                      if (all != null) openViewer(context, photo, all);
                    },
                  ),
                PhotosView.graph => const GraphView(key: ValueKey('graph')),
              },
            ),
          ),
        ],
      ),
    );
  }
}
