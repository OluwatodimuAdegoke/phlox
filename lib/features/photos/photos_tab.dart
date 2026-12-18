import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/thread_colors.dart';
import '../../core/theme/thread_theme.dart';
import '../../core/widgets/thread_widgets.dart';
import '../../data/providers.dart';
import '../graph/graph_view.dart';
import '../viewer/photo_viewer.dart';
import 'photo_grid.dart';

enum PhotosView { graph, grid }

/// Which view the Photos tab shows. Opens on the graph the first time.
/// TODO(phase 1, step 6): remember the last view across app restarts.
class PhotosViewNotifier extends Notifier<PhotosView> {
  @override
  PhotosView build() => PhotosView.graph;

  void show(PhotosView view) => state = view;
}

final photosViewProvider = NotifierProvider<PhotosViewNotifier, PhotosView>(PhotosViewNotifier.new);

class PhotosTab extends ConsumerWidget {
  const PhotosTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ThreadColors.of(context);
    final view = ref.watch(photosViewProvider);
    final backup = ref.watch(backupStatusProvider);
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 4, 0),
            child: Row(
              children: [
                const Expanded(child: PageTitle('photos')),
                Semantics(
                  button: true,
                  label: 'settings',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {}, // settings screen comes in step 6
                    child: const SizedBox(width: 48, height: 48, child: Center(child: SettingsIcon())),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: BackupLine(
              progress: backup.progress,
              label: backup.label,
              trailing: backup.network,
              onTap: () {}, // backup screen comes in step 6
            ),
          ),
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
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => ref.read(showThreadProvider.notifier).toggle(),
                      child: SizedBox(
                        height: 40,
                        child: Center(
                          child: Text(
                            ref.watch(showThreadProvider) ? 'content · time' : 'content',
                            style: ThreadText.mono(11, color: c.muted),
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
