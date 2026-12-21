import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/phlox_colors.dart';
import '../../core/theme/phlox_theme.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../../core/icons/tabler_glyph.dart';
import '../../core/icons/tabler_icons.dart';
import '../../core/widgets/retry_image.dart';
import '../../core/widgets/shown_thumbs.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../viewer/photo_viewer.dart';
import 'mosaic_layout.dart';
import 'photos_tab.dart';
import '../../core/widgets/pressable.dart';

/// The Photos grid: one bento mosaic per month, a thread down the left edge
/// with a knot per month, and a month ruler on the right for fast scrolling.
class PhotoGrid extends ConsumerStatefulWidget {
  const PhotoGrid({super.key, this.onOpenPhoto});

  final void Function(Photo photo, List<Photo> context)? onOpenPhoto;

  @override
  ConsumerState<PhotoGrid> createState() => _PhotoGridState();
}

// Layout constants, from the design (390pt wide artboard).
const _leftPad = 44.0; // content starts right of the thread
const _rightPad = 36.0; // room for the month ruler
const _threadX = 21.0; // the thread's x position
const _gap = 6.0;
const _headerTop = 8.0;
const _headerRow = 24.0;
const _headerBottom = 10.0;
const _sectionBottom = 22.0;
const _topPad = 4.0;

class _PhotoGridState extends ConsumerState<PhotoGrid> {
  final _scroll = ScrollController();
  final _expanded = <String>{};
  int _current = 0;
  List<double> _offsets = const [];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final y = _scroll.offset + 1;
    var i = 0;
    while (i + 1 < _offsets.length && _offsets[i + 1] <= y) {
      i++;
    }
    if (i != _current) setState(() => _current = i);
  }

  MosaicLayout _layoutFor(MonthGroup m, int index) =>
      MosaicLayout.forMonth(m.photos.length, expanded: _expanded.contains(m.key), variant: index);

  double _sectionHeight(MosaicLayout l, double rowH) {
    final grid = l.rows == 0 ? 0.0 : l.rows * rowH + (l.rows - 1) * _gap;
    return _headerTop + _headerRow + _headerBottom + grid + _sectionBottom;
  }

  void _jumpTo(int index) {
    if (index < 0 || index >= _offsets.length || !_scroll.hasClients) return;
    final target = min(_offsets[index], _scroll.position.maxScrollExtent);
    _scroll.animateTo(target, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
  }

  void _toggle(MonthGroup m) => setState(() {
        if (!_expanded.remove(m.key)) _expanded.add(m.key);
      });

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final months = ref.watch(monthsProvider);
    final picked = ref.watch(gridPickProvider);
    final pick = ref.read(gridPickProvider.notifier);
    return months.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Center(child: Text("couldn't load photos", style: PhloxText.mono(12, color: c.muted))),
      data: (months) {
        if (months.isEmpty) {
          return Center(child: Text('no photos yet', style: PhloxText.mono(12, color: c.muted)));
        }
        return LayoutBuilder(builder: (context, box) {
          final gridW = box.maxWidth - _leftPad - _rightPad;
          final colW = (gridW - _gap * (MosaicLayout.columns - 1)) / MosaicLayout.columns;
          final rowH = colW; // square cells, like the design
          final layouts = [for (var i = 0; i < months.length; i++) _layoutFor(months[i], i)];
          final offsets = <double>[];
          var y = _topPad;
          for (final l in layouts) {
            offsets.add(y - _topPad);
            y += _sectionHeight(l, rowH);
          }
          _offsets = offsets;
          final now = DateTime.now();

          return Stack(
            children: [
              Positioned(left: _threadX, top: 0, bottom: 0, width: 1, child: ColoredBox(color: c.thread)),
              CustomScrollView(
                controller: _scroll,
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(_leftPad, _topPad, _rightPad, 24),
                    sliver: SliverList.builder(
                      itemCount: months.length,
                      itemBuilder: (context, i) => _MonthSection(
                        month: months[i],
                        layout: layouts[i],
                        colW: colW,
                        rowH: rowH,
                        height: _sectionHeight(layouts[i], rowH),
                        label: months[i].label(now),
                        expanded: _expanded.contains(months[i].key),
                        onToggle: () => _toggle(months[i]),
                        onOpen: (p) => widget.onOpenPhoto?.call(p, months[i].photos),
                        picked: picked,
                        onPick: (p) => pick.toggle(p.id),
                        onStartPicking: (p) => pick.start(p.id),
                      ),
                    ),
                  ),
                ],
              ),
              Positioned(
                right: 2,
                top: 8,
                bottom: 24,
                width: 32,
                child: _MonthRuler(
                  labels: [for (final m in months) m.shortLabel(now)],
                  current: _current,
                  onPick: _jumpTo,
                ),
              ),
            ],
          );
        });
      },
    );
  }
}

class _MonthSection extends StatelessWidget {
  const _MonthSection({
    required this.month,
    required this.layout,
    required this.colW,
    required this.rowH,
    required this.height,
    required this.label,
    required this.expanded,
    required this.onToggle,
    required this.onOpen,
    this.picked,
    this.onPick,
    this.onStartPicking,
  });

  /// While picking: the picked photo ids. Null when not picking.
  final Set<String>? picked;
  final ValueChanged<Photo>? onPick;
  final ValueChanged<Photo>? onStartPicking;

  final MonthGroup month;
  final MosaicLayout layout;
  final double colW;
  final double rowH;
  final double height;
  final String label;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<Photo> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final n = month.photos.length;
    // Bigger months get slightly bigger knots.
    final knot = 11.0 + min(7.0, n / 8);
    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: _threadX - _leftPad - knot / 2 + 0.5,
            top: _headerTop + (_headerRow - knot) / 2,
            child: Knot(size: knot),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: _headerTop,
            height: _headerRow,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: Text(label, style: PhloxText.sans(17, weight: FontWeight.w500, color: c.ink))),
                Pressable(
                  behavior: HitTestBehavior.opaque,
                  onTap: expanded ? onToggle : null,
                  child: Text(expanded ? '$n · less' : '$n', style: PhloxText.mono(12, color: c.muted)),
                ),
              ],
            ),
          ),
          for (var i = 0; i < layout.slots.length; i++)
            _positioned(
              layout.slots[i],
              (i == layout.slots.length - 1 && layout.more > 0)
                  ? PhotoTile(photo: month.photos[i], more: layout.more, onTap: onToggle)
                  : PhotoTile(
                      photo: month.photos[i],
                      selected: picked?.contains(month.photos[i].id),
                      // Picking: a tap picks, holding opens the photo.
                      onTap: picked != null ? () => onPick?.call(month.photos[i]) : () => onOpen(month.photos[i]),
                      onLongPress: picked != null ? () => onOpen(month.photos[i]) : () => onStartPicking?.call(month.photos[i]),
                    ),
              // Tied to its photo, so a re-laid-out month never shows one
              // photo's picture in another's place.
              key: ValueKey(month.photos[i].id),
            ),
        ],
      ),
    );
  }

  Widget _positioned(TileSlot s, Widget child, {Key? key}) {
    const top = _headerTop + _headerRow + _headerBottom;
    return Positioned(
      key: key,
      left: s.col * (colW + _gap),
      top: top + s.row * (rowH + _gap),
      width: s.colSpan * colW + (s.colSpan - 1) * _gap,
      height: s.rowSpan * rowH + (s.rowSpan - 1) * _gap,
      child: child,
    );
  }
}

class PhotoTile extends StatelessWidget {
  const PhotoTile({super.key, required this.photo, this.more = 0, this.hero = true, required this.onTap, this.onLongPress, this.selected});

  final Photo photo;

  /// While picking photos: whether this one is picked. Null otherwise.
  final bool? selected;
  final VoidCallback? onLongPress;

  /// Off where the same photo may be in another tab's grid at once.
  final bool hero;
  final int more;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return LayoutBuilder(builder: (context, box) {
      final dpr = MediaQuery.devicePixelRatioOf(context);
      // Decode only as big as the tile needs, never the full photo.
      final decodeW = (max(box.maxWidth, box.maxHeight * photo.aspectRatio) * dpr).round();
      final thumb = ResizeImage(photo.image, width: decodeW, policy: ResizeImagePolicy.fit);
      if (more == 0) ShownThumbs.note(photo.id, thumb);
      return Semantics(
        button: true,
        label: more > 0 ? '$more more photos' : '${photo.isVideo ? 'video' : 'photo'}${photo.backedUp ? '' : ', not backed up yet'}',
        selected: selected,
        child: Pressable(
          dim: 0.3,
          onTap: onTap,
          onLongPress: onLongPress,
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            padding: EdgeInsets.all(selected == true ? 6 : 0),
            child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: c.line),
                Hero(
                  // The "+N" tile isn't a photo you open, so it has no hero.
                  tag: more > 0 || !hero ? Object() : heroTag(photo),
                  child: RetryImage(image: thumb, fadeIn: true),
                ),
                if (more == 0 && photo.isVideo)
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: _Badge(children: [
                      const PhloxIcon(PhloxIconKind.play, size: 10, color: Colors.white),
                      if (photo.durationMs > 0) ...[const SizedBox(width: 3), Text(photo.durationLabel, style: PhloxText.mono(10, color: Colors.white))],
                    ]),
                  ),
                if (more == 0 && !photo.backedUp)
                  const Positioned(
                    right: 6,
                    top: 6,
                    child: _Badge(children: [PhloxIcon(PhloxIconKind.notBackedUp, size: 11, color: Colors.white)]),
                  ),
                if (more > 0) ...[
                  ColoredBox(color: c.accent.withValues(alpha: 0.88)),
                  Center(child: Text('+$more', style: PhloxText.sans(17, weight: FontWeight.w500, color: c.onAccent))),
                ],
                if (selected != null) Positioned(left: 6, top: 6, child: _PickMark(on: selected!)),
              ],
            ),
          ),
          ),
        ),
      );
    });
  }
}

/// The round mark on a tile while picking: filled and ticked when picked.
class _PickMark extends StatelessWidget {
  const _PickMark({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      width: 22,
      height: 22,
      decoration: BoxDecoration(shape: BoxShape.circle, color: on ? c.accent : Colors.black26, border: Border.all(color: Colors.white, width: 1.5)),
      child: on ? Center(child: TablerGlyph(tablerIcons['check']!, size: 14, color: c.onAccent)) : null,
    );
  }
}

/// A small dark chip over a tile: a video's length, or "not backed up".
class _Badge extends StatelessWidget {
  const _Badge({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(6)),
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      );
}

/// Month labels down the right edge, with ticks between them. Tap or drag
/// to jump to a month; the month on screen is shown in the accent color.
class _MonthRuler extends StatelessWidget {
  const _MonthRuler({required this.labels, required this.current, required this.onPick});

  final List<String> labels;
  final int current;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    // Show at most 9 labels; long libraries skip some (the drag still
    // reaches every month).
    final step = max(1, (labels.length / 9).ceil());
    final shown = [for (var i = 0; i < labels.length; i += step) i];

    return LayoutBuilder(builder: (context, box) {
      void pick(double y) {
        if (labels.length == 1) return onPick(0);
        final f = (y / box.maxHeight).clamp(0.0, 1.0);
        onPick((f * (labels.length - 1)).round());
      }

      final children = <Widget>[];
      for (var k = 0; k < shown.length; k++) {
        final i = shown[k];
        final active = i == current || (current > i && (k + 1 == shown.length || current < shown[k + 1]));
        children.add(Text(labels[i],
            style: PhloxText.mono(11, color: active ? c.accent : c.muted, weight: active ? FontWeight.w500 : FontWeight.w400)));
        if (k + 1 < shown.length) {
          for (var t = 0; t < 2; t++) {
            children.add(Container(width: 8, height: 1, color: c.tick));
          }
        }
      }

      return Semantics(
        label: 'month ruler',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => pick(d.localPosition.dy),
          onVerticalDragUpdate: (d) => pick(d.localPosition.dy),
          child: Column(
            mainAxisAlignment: shown.length == 1 ? MainAxisAlignment.start : MainAxisAlignment.spaceBetween,
            children: children,
          ),
        ),
      );
    });
  }
}
