import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/thread_colors.dart';
import '../../core/theme/thread_theme.dart';
import '../../core/widgets/thread_widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import 'album_sheets.dart';
import '../photos/photo_set_page.dart';
import '../shell/tab_header.dart';
import 'trash_page.dart';

/// Albums as a row of covers, then favorites, videos, on this phone only,
/// archive and trash as knots on a thread.
class LibraryTab extends ConsumerWidget {
  const LibraryTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ThreadColors.of(context);
    final collections = ref.watch(collectionsProvider).value;
    final favorites = ref.watch(favoritePhotosProvider);
    final trash = ref.watch(trashPhotosProvider);
    String photos(int n) => n == 1 ? '1 photo' : '$n photos';

    final rows = collections == null
        ? const <_Row>[]
        : [
            _Row('favorites', favorites, knot: c.ink, empty: 'tap favorite on a photo to add it here'),
            _Row('videos', collections.videos, knot: c.ink, empty: 'no videos yet'),
            _Row('on this phone only', collections.phoneOnly, knot: c.accent, sub: 'not backed up yet', subColor: c.accent, empty: 'everything is backed up'),
            _Row('archive', collections.archive, knot: c.dotLater, empty: 'nothing archived'),
            _Row('trash', trash, knot: c.dotLater, sub: 'deleted for good after 30 days', empty: 'trash is empty'),
          ];

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const TabHeader('library'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
            child: Row(
              children: [
                Expanded(child: Text('albums', style: ThreadText.sans(17, weight: FontWeight.w500, color: c.ink))),
                Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => createAlbum(context, ref),
                    child: SizedBox(
                      height: 44,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Center(child: Text('+ new album', style: ThreadText.mono(12, color: c.ink))),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 148 + 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: collections?.albums.length ?? 0,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final a = collections!.albums[i];
                return _AlbumCover(
                  album: a,
                  count: photos(a.photos.length),
                  onTap: () => openPhotoSet(context, title: a.name, subtitle: photos(a.photos.length), photos: a.photos),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Stack(
              children: [
                // The thread through the knots.
                Positioned(left: 5, top: 0, bottom: 0, child: SizedBox(width: 1, child: ColoredBox(color: c.thread))),
                Column(
                  children: [
                    for (final r in rows)
                      _LibraryRow(
                        row: r,
                        onTap: () => r.name == 'trash'
                            ? openTrash(context)
                            : openPhotoSet(context, title: r.name, subtitle: photos(r.photos.length), photos: r.photos, empty: r.empty),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Row {
  const _Row(this.name, this.photos, {required this.knot, this.sub, this.subColor, required this.empty});

  final String name;
  final List<Photo> photos;
  final Color knot;
  final String? sub;
  final Color? subColor;
  final String empty;
}

class _LibraryRow extends StatelessWidget {
  const _LibraryRow({required this.row, required this.onTap});

  final _Row row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = ThreadColors.of(context);
    return Semantics(
      button: true,
      label: '${row.name}, ${row.photos.length}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 58),
          child: Row(
            children: [
              SizedBox(width: 28, child: Align(alignment: Alignment.centerLeft, child: Knot(size: 11, color: row.knot))),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 58),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(row.name, style: ThreadText.sans(16, color: c.ink)),
                              if (row.sub != null) ...[
                                const SizedBox(height: 2),
                                Text(row.sub!, style: ThreadText.mono(11, color: row.subColor ?? c.muted)),
                              ],
                            ],
                          ),
                        ),
                        Text('${row.photos.length}', style: ThreadText.mono(13, color: c.muted)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlbumCover extends StatelessWidget {
  const _AlbumCover({required this.album, required this.count, required this.onTap});

  final Album album;
  final String count;
  final VoidCallback onTap;

  static const size = 148.0;

  @override
  Widget build(BuildContext context) {
    final c = ThreadColors.of(context);
    final cover = album.cover;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Semantics(
      button: true,
      label: '${album.name}, $count',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: size,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox.square(
                  dimension: size,
                  child: ColoredBox(
                    color: c.line,
                    child: cover == null
                        ? null
                        : Image(
                            image: ResizeImage(cover.image, width: (size * dpr * max(1, cover.aspectRatio)).round(), policy: ResizeImagePolicy.fit),
                            fit: BoxFit.cover,
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(album.name, style: ThreadText.sans(15, color: c.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(count, style: ThreadText.mono(11, color: c.muted)),
            ],
          ),
        ),
      ),
    );
  }
}
