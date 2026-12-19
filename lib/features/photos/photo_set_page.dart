import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/thread_colors.dart';
import '../../core/theme/thread_theme.dart';
import '../../core/widgets/thread_widgets.dart';
import '../../data/models.dart';
import '../viewer/photo_viewer.dart';
import 'mosaic_layout.dart';
import 'photo_grid.dart';
import '../../core/widgets/pressable.dart';

/// Photos as one mosaic block (no "+N" tile), tapping opens the viewer
/// with just these photos.
class PhotoMosaic extends StatelessWidget {
  const PhotoMosaic({super.key, required this.photos, this.hero = true, this.inTrash = false});

  /// Newest (or closest) first.
  final List<Photo> photos;

  /// Off where the same photo can also be on screen in another tab.
  final bool hero;

  /// Photos in the trash open with restore and delete-for-good.
  final bool inTrash;

  static const gap = 6.0;

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) return const SizedBox.shrink();
    final layout = MosaicLayout.forMonth(photos.length, expanded: true);
    return LayoutBuilder(builder: (context, box) {
      final col = (box.maxWidth - gap * (MosaicLayout.columns - 1)) / MosaicLayout.columns;
      final height = layout.rows * col + (layout.rows - 1) * gap;
      return SizedBox(
        height: height,
        child: Stack(
          children: [
            for (var i = 0; i < layout.slots.length; i++)
              Positioned(
                left: layout.slots[i].col * (col + gap),
                top: layout.slots[i].row * (col + gap),
                width: layout.slots[i].colSpan * col + (layout.slots[i].colSpan - 1) * gap,
                height: layout.slots[i].rowSpan * col + (layout.slots[i].rowSpan - 1) * gap,
                child: PhotoTile(photo: photos[i], hero: hero, onTap: () => openViewer(context, photos[i], photos, inTrash: inTrash)),
              ),
          ],
        ),
      );
    });
  }
}

Future<void> openPhotoSet(BuildContext context, {required String title, required String subtitle, required List<Photo> photos, String empty = 'nothing here yet'}) {
  return Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => PhotoSetPage(title: title, subtitle: subtitle, photos: photos, empty: empty),
  ));
}

/// A page of photos under a title: an album, a cluster, favorites, trash.
class PhotoSetPage extends StatelessWidget {
  const PhotoSetPage({super.key, required this.title, required this.subtitle, required this.photos, this.empty = 'nothing here yet', this.action, this.inTrash = false});

  final String title;

  /// The mono line under the title ("9 photos · sep – nov").
  final String subtitle;

  /// Newest first.
  final List<Photo> photos;

  /// Shown when there are no photos.
  final String empty;

  /// A text button at the top right ("empty trash").
  final Widget? action;

  final bool inTrash;

  @override
  Widget build(BuildContext context) {
    final c = ThreadColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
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
                        child: Pressable(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.of(context).maybePop(),
                          child: const SizedBox(width: 48, height: 48, child: Center(child: ThreadIcon(ThreadIconKind.back))),
                        ),
                      ),
                      const Spacer(),
                      ?action,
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
                      PageTitle(title),
                      const SizedBox(height: 6),
                      Text(subtitle, style: ThreadText.mono(11, color: c.muted)),
                    ],
                  ),
                ),
              ),
              if (photos.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 80),
                    child: Center(child: Text(empty, style: ThreadText.mono(12, color: c.muted))),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  sliver: SliverToBoxAdapter(child: PhotoMosaic(photos: photos, inTrash: inTrash)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
