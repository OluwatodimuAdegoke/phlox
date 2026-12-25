import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/phlox_colors.dart';
import '../../core/theme/phlox_theme.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../library/trash_flow.dart';
import '../viewer/photo_viewer.dart';
import 'mosaic_layout.dart';
import 'photo_grid.dart';
import '../../core/widgets/pressable.dart';

/// Photos as one mosaic block (no "+N" tile), tapping opens the viewer
/// with just these photos.
class PhotoMosaic extends StatelessWidget {
  const PhotoMosaic({super.key, required this.photos, this.hero = true, this.inTrash = false, this.picked, this.onPick, this.onStartPicking});

  /// Newest (or closest) first.
  final List<Photo> photos;

  /// Off where the same photo can also be on screen in another tab.
  final bool hero;

  /// Photos in the trash open with restore and delete-for-good.
  final bool inTrash;

  /// While picking: the picked photo ids. Null when not picking.
  final Set<String>? picked;

  /// Tapping a tile while picking.
  final void Function(Photo photo)? onPick;

  /// Holding a tile starts picking, with that one picked.
  final void Function(Photo photo)? onStartPicking;

  static const gap = 6.0;

  /// One tile, placed [top] grid rows up (0 for the whole mosaic, the
  /// band's first row for one band).
  Widget _tile(BuildContext context, MosaicLayout layout, int i, double col, int top) {
    final slot = layout.slots[i];
    final photo = photos[i];
    return Positioned(
      key: ValueKey(photo.id),
      left: slot.col * (col + gap),
      top: (slot.row - top) * (col + gap),
      width: slot.colSpan * col + (slot.colSpan - 1) * gap,
      height: slot.rowSpan * col + (slot.rowSpan - 1) * gap,
      child: PhotoTile(
        photo: photo,
        hero: hero,
        selected: picked?.contains(photo.id),
        onTap: picked != null ? () => onPick?.call(photo) : () => openViewer(context, photo, photos, inTrash: inTrash),
        // Holding starts picking; while picking, it opens the photo.
        onLongPress: picked != null ? () => openViewer(context, photo, photos, inTrash: inTrash) : onStartPicking == null ? null : () => onStartPicking!(photo),
      ),
    );
  }

  static double _height(int rows, double col) => rows * col + (rows - 1) * gap;

  static double _col(double width) => (width - gap * (MosaicLayout.columns - 1)) / MosaicLayout.columns;

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) return const SizedBox.shrink();
    final layout = MosaicLayout.forMonth(photos.length, expanded: true);
    return LayoutBuilder(builder: (context, box) {
      final col = _col(box.maxWidth);
      return SizedBox(
        height: _height(layout.rows, col),
        child: Stack(children: [for (var i = 0; i < layout.slots.length; i++) _tile(context, layout, i, col, 0)]),
      );
    });
  }

  /// The same mosaic as a sliver, built a band of rows at a time as it
  /// scrolls into view: a long album or the trash asks only for the
  /// pictures on screen, top first.
  Widget sliver() {
    if (photos.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());
    final layout = MosaicLayout.forMonth(photos.length, expanded: true);
    final bands = mosaicBands(layout);
    return SliverLayoutBuilder(builder: (context, constraints) {
      final col = _col(constraints.crossAxisExtent);
      return SliverList.builder(
        itemCount: bands.length,
        itemBuilder: (context, b) {
          final band = bands[b];
          return Padding(
            padding: EdgeInsets.only(bottom: b == bands.length - 1 ? 0 : gap),
            child: SizedBox(
              height: _height(band.rows, col),
              child: Stack(children: [for (final i in band.tiles) _tile(context, layout, i, col, band.top)]),
            ),
          );
        },
      );
    });
  }
}

/// A run of grid rows no tile crosses out of: its first row, how many
/// rows, and its tiles (by index).
typedef MosaicBand = ({int top, int rows, List<int> tiles});

/// Cuts [layout] into bands, wherever no tile spans from one row into the
/// next.
List<MosaicBand> mosaicBands(MosaicLayout layout) {
  final order = [for (var i = 0; i < layout.slots.length; i++) i]..sort((a, b) => layout.slots[a].row.compareTo(layout.slots[b].row));
  final bands = <MosaicBand>[];
  var tiles = <int>[];
  var top = 0;
  var bottom = 0;
  for (final i in order) {
    final s = layout.slots[i];
    if (tiles.isNotEmpty && s.row >= bottom) {
      bands.add((top: top, rows: bottom - top, tiles: tiles));
      tiles = [];
      top = s.row;
    }
    tiles.add(i);
    if (s.row + s.rowSpan > bottom) bottom = s.row + s.rowSpan;
  }
  if (tiles.isNotEmpty) bands.add((top: top, rows: bottom - top, tiles: tiles));
  return bands;
}

Future<void> openPhotoSet(BuildContext context, {required String title, required String subtitle, required List<Photo> photos, String empty = 'nothing here yet'}) {
  return Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => PhotoSetPage(title: title, subtitle: subtitle, photos: photos, empty: empty),
  ));
}

/// A page of photos under a title: an album, a cluster, favorites, trash.
///
/// Outside the trash, "select" (or holding a photo) picks photos to move to
/// the trash.
class PhotoSetPage extends ConsumerStatefulWidget {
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
  ConsumerState<PhotoSetPage> createState() => _PhotoSetPageState();
}

class _PhotoSetPageState extends ConsumerState<PhotoSetPage> {
  /// Picked photo ids; null when not picking.
  Set<String>? _picked;

  /// Without photos moved to the trash since the page opened (here or in
  /// the viewer). The trash page keeps its own list.
  List<Photo> get _photos {
    if (widget.inTrash) return widget.photos;
    final gone = ref.watch(removedNowProvider);
    return [for (final p in widget.photos) if (!gone.contains(p.id)) p];
  }

  void _pick(Photo p) => setState(() {
        final picked = _picked!;
        if (!picked.remove(p.id)) picked.add(p.id);
      });

  Future<void> _trash() async {
    final removed = ref.read(removedNowProvider);
    final picked = [for (final p in widget.photos) if (_picked!.contains(p.id) && !removed.contains(p.id)) p];
    final gone = await trashPhotos(context, ref, picked);
    if (!mounted || gone.isEmpty) return;
    setState(() => _picked = null);
  }

  Widget _textButton(String text, Color color, VoidCallback onTap) => Semantics(
        button: true,
        child: Pressable(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(height: 48, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Center(child: Text(text, style: PhloxText.mono(12, color: color))))),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final photos = _photos;
    final picked = _picked;
    final canPick = !widget.inTrash && photos.isNotEmpty;
    // Only what's still on the page (a photo trashed elsewhere leaves it).
    final pickedHere = picked == null ? 0 : photos.where((p) => picked.contains(p.id)).length;
    final all = picked != null && pickedHere == photos.length;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
      // Back while picking stops picking, not the page.
      child: PopScope(
        canPop: picked == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _picked = null);
        },
        child: Scaffold(
        backgroundColor: c.background,
        bottomNavigationBar: picked == null ? null : TrashBar(count: pickedHere, onTrash: _trash),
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
                          child: const SizedBox(width: 48, height: 48, child: Center(child: PhloxIcon(PhloxIconKind.back))),
                        ),
                      ),
                      const Spacer(),
                      if (picked == null) ...[
                        ?widget.action,
                        if (canPick) _textButton('select', c.ink, () => setState(() => _picked = {})),
                      ] else ...[
                        _textButton(all ? 'none' : 'all', c.ink, () => setState(() => _picked = all ? {} : {for (final p in photos) p.id})),
                        _textButton('cancel', c.muted, () => setState(() => _picked = null)),
                      ],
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
                      PageTitle(widget.title),
                      const SizedBox(height: 6),
                      Text(picked == null ? widget.subtitle : '$pickedHere of ${photos.length} picked', style: PhloxText.mono(11, color: picked == null ? c.muted : c.accent)),
                    ],
                  ),
                ),
              ),
              if (photos.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 80),
                    child: Center(child: Text(widget.empty, style: PhloxText.mono(12, color: c.muted))),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  sliver: PhotoMosaic(
                    photos: photos,
                    inTrash: widget.inTrash,
                    picked: picked,
                    onPick: _pick,
                    onStartPicking: canPick ? (p) => setState(() => _picked = {p.id}) : null,
                  ).sliver(),
                ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

/// "move 3 to trash" along the bottom while picking: the app's own
/// main button.
class TrashBar extends StatelessWidget {
  const TrashBar({super.key, required this.count, required this.onTrash});

  final int count;
  final VoidCallback onTrash;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: c.background, border: Border(top: BorderSide(color: c.line))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: PrimaryButton(label: count > 0 ? 'move $count to trash' : 'pick photos to move to trash', onTap: count > 0 ? onTrash : null),
        ),
      ),
    );
  }
}
