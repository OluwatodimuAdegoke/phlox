import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/thread_colors.dart';
import '../../core/theme/thread_theme.dart';
import '../../core/widgets/thread_widgets.dart';
import '../../data/graph_models.dart';
import '../../data/models.dart';
import '../photos/mosaic_layout.dart';
import '../photos/photo_grid.dart';
import '../viewer/photo_viewer.dart';

/// Opens a cluster: every photo in it as one mosaic, newest first.
Future<void> openCluster(BuildContext context, GraphCluster cluster, List<Photo> photos) {
  return Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClusterPage(cluster: cluster, photos: photos)));
}

class ClusterPage extends StatelessWidget {
  const ClusterPage({super.key, required this.cluster, required this.photos});

  final GraphCluster cluster;

  /// Newest first.
  final List<Photo> photos;

  static const _gap = 6.0;

  @override
  Widget build(BuildContext context) {
    final c = ThreadColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final layout = MosaicLayout.forMonth(photos.length, expanded: true);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: c.background,
        body: SafeArea(
          bottom: false,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
                  child: Row(
                    children: [
                      Semantics(
                        button: true,
                        label: 'back',
                        excludeSemantics: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.of(context).maybePop(),
                          child: const SizedBox(width: 48, height: 48, child: Center(child: ThreadIcon(ThreadIconKind.back))),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PageTitle(cluster.label),
                      const SizedBox(height: 6),
                      Text(
                        '${cluster.size} photos · ${cluster.dateRange(DateTime.now())}',
                        style: ThreadText.mono(11, color: c.muted),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                sliver: SliverToBoxAdapter(
                  child: LayoutBuilder(builder: (context, box) {
                    final col = (box.maxWidth - _gap * (MosaicLayout.columns - 1)) / MosaicLayout.columns;
                    final height = layout.rows * col + (layout.rows - 1) * _gap;
                    return SizedBox(
                      height: height,
                      child: Stack(
                        children: [
                          for (var i = 0; i < layout.slots.length; i++)
                            Positioned(
                              left: layout.slots[i].col * (col + _gap),
                              top: layout.slots[i].row * (col + _gap),
                              width: layout.slots[i].colSpan * col + (layout.slots[i].colSpan - 1) * _gap,
                              height: layout.slots[i].rowSpan * col + (layout.slots[i].rowSpan - 1) * _gap,
                              child: PhotoTile(photo: photos[i], onTap: () => openViewer(context, photos[i], photos)),
                            ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
