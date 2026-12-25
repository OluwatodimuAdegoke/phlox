import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/phlox_colors.dart';
import '../../core/theme/phlox_theme.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../../core/widgets/retry_image.dart';
import '../../core/widgets/shown_thumbs.dart';
import '../../data/backup/live_backup.dart' show phoneDbProvider;
import '../../data/db/phone_db.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';
import '../../data/providers.dart';
import '../../data/settings/settings.dart';
import 'video_view.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/library/share_copy.dart';
import '../library/album_sheets.dart';
import '../library/trash_flow.dart';
import '../graph/cluster_page.dart';
import '../../core/widgets/pressable.dart';

/// Opens the viewer on [photo], swiping through [photos] (newest first).
/// From the trash ([inTrash]) the actions are restore and delete for good.
Future<void> openViewer(BuildContext context, Photo photo, List<Photo> photos, {bool inTrash = false}) {
  final index = max(0, photos.indexWhere((p) => p.id == photo.id));
  return Navigator.of(context).push(PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (_, _, _) => PhotoViewer(photos: photos, initialIndex: index, inTrash: inTrash),
    transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
  ));
}

String heroTag(Photo p) => 'photo-${p.id}';

const _weekdays = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
const _months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
String _two(int n) => n.toString().padLeft(2, '0');
String _time(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

/// "tue 16 dec · 14:02", with the year added when it isn't this year.
String viewerDate(DateTime t, DateTime now) {
  final year = t.year == now.year ? '' : ' ${t.year}';
  return '${_weekdays[t.weekday - 1]} ${t.day} ${_months[t.month - 1]}$year · ${_time(t)}';
}

/// The photo viewer, "print on paper": the photo as a print with a border,
/// frame number and time, the previous and next prints peeking in at the
/// edges, then details, that day's photos as dots on a thread, and plain
/// text actions.
class PhotoViewer extends ConsumerStatefulWidget {
  const PhotoViewer({super.key, required this.photos, required this.initialIndex, this.inTrash = false});

  final List<Photo> photos;
  final int initialIndex;
  final bool inTrash;

  @override
  ConsumerState<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends ConsumerState<PhotoViewer> {
  late int _index = widget.initialIndex;
  // A copy: a photo trashed or deleted here leaves it, and the next one shows.
  late final List<Photo> _photos = [...widget.photos];
  PageController? _pages;
  double _fraction = 0;

  Photo get _photo => _photos[_index];

  /// [photo] is gone: show the one after it (or before, at the end), or
  /// close when it was the last.
  void _gone(Photo photo, NavigatorState nav) {
    final i = _photos.indexWhere((p) => p.id == photo.id);
    if (i < 0) return;
    if (_photos.length == 1) {
      nav.pop();
      return;
    }
    final old = _pages;
    setState(() {
      _photos.removeAt(i);
      if (i < _index || _index >= _photos.length) _index--;
      // A new controller starts on the new index; the old one goes after this frame.
      _pages = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
  }

  PageController _controllerFor(double fraction) {
    if (_pages == null || _fraction != fraction) {
      final page = _pages?.hasClients == true ? _pages!.page?.round() ?? _index : _index;
      // Still attached to the page view this frame: it goes after.
      final old = _pages;
      if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      _fraction = fraction;
      _pages = PageController(initialPage: page, viewportFraction: fraction);
    }
    return _pages!;
  }

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    _pages?.animateToPage(index, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  /// The ⋯ menu: what can be done with this photo.
  Future<void> _more() async {
    final photo = _photo;
    final c = PhloxColors.of(context);
    final options = <(String, String, Color?)>[
      if (!widget.inTrash) ('edit', 'edit', null),
      ('share', 'share', null),
      if (photo.backedUp && !widget.inTrash) ...[
        ('album', 'add to album', null),
        ('save', 'save original to phone', null),
        ('trash', 'move to trash', c.danger),
      ],
      if (!photo.backedUp) ('delete', 'delete from phone', c.danger),
    ];
    final picked = await showPhloxSheet<String>(
      context,
      title: photo.isVideo ? 'this video' : 'this photo',
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (id, text, color) in options) SheetOption(text: text, color: color, onTap: () => Navigator.of(context).pop(id)),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    await _act(picked);
  }

  /// Opens the photo in the editor picked on the phone. The phone's own
  /// copy when there is one, so the edit saves beside it and backs up;
  /// otherwise the original from the Pi.
  Future<void> _edit(Photo photo, CollectionsSource source) async {
    const edit = MethodChannel('phlox/edit');
    try {
      final mediaId = await source.phoneCopy(photo);
      String? path;
      if (mediaId == null) {
        if (mounted) showNote(context, 'getting the original from your server…');
        path = (await source.originalFile(photo))?.path;
        if (path == null) throw StateError('no file');
      }
      final opened = await edit.invokeMethod<bool>('edit', {'mediaId': mediaId, 'path': path, 'isVideo': photo.isVideo});
      if (opened != true && mounted) showNote(context, 'no app on this phone can edit ${photo.isVideo ? 'videos' : 'photos'}');
    } on Object {
      if (mounted) showNote(context, "couldn't open it for editing");
    }
  }

  /// One action on this photo: edit, share, album, save, trash or delete.
  Future<void> _act(String action) async {
    final photo = _photo;
    final source = ref.read(collectionsSourceProvider);
    if (action == 'trash' && !photo.backedUp) action = 'delete';
    if ((action == 'album' || action == 'save') && !photo.backedUp) {
      showNote(context, 'this one is only on the phone. it can be added once it has backed up');
      return;
    }
    switch (action) {
      case 'edit':
        await _edit(photo, source);
      case 'share':
        final here = await source.phoneCopy(photo) != null;
        if (!mounted) return;
        showNote(context, here ? 'opening share…' : 'getting the original from your server…');
        try {
          var file = await source.originalFile(photo);
          if (file == null) throw StateError('no file');
          if (ref.read(settingsProvider).shareWithoutLocation) {
            final folder = Directory('${(await getTemporaryDirectory()).path}/share');
            // Only the last shared copy is kept: the app it went to has read it by now.
            if (await folder.exists()) await folder.delete(recursive: true);
            try {
              file = await withoutLocation(file, folder, isVideo: photo.isVideo);
            } on Object {
              if (mounted) showNote(context, "couldn't remove the location, so it wasn't shared. turn off 'share without location' in settings to send it as it is");
              return;
            }
          }
          await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], fileNameOverrides: [shareName(file)]));
        } on Object {
          if (mounted) showNote(context, "couldn't get the file to share");
        }
      case 'album':
        await addToAlbum(context, ref, {photo.id});
      case 'save':
        // Already here: saving would only make a second copy.
        if (await source.phoneCopy(photo) != null) {
          if (mounted) showNote(context, 'already on this phone');
          return;
        }
        if (!mounted) return;
        showNote(context, 'saving the original…');
        try {
          await source.saveToPhone(photo);
          if (mounted) showNote(context, 'saved to pictures/phlox');
        } on Object {
          if (mounted) showNote(context, "couldn't save it");
        }
      case 'trash':
        final nav = Navigator.of(context);
        final gone = await trashPhotos(context, ref, [photo]);
        if (gone.isNotEmpty && mounted) _gone(photo, nav);
      case 'delete':
        final nav = Navigator.of(context);
        final bool gone;
        try {
          gone = await source.deleteFromPhone(photo);
        } on Object {
          if (mounted) showNote(context, "couldn't delete it from the phone");
          return;
        }
        if (!mounted) return;
        if (gone) {
          ref.read(removedNowProvider.notifier).add({photo.id});
          showNote(context, 'deleted from the phone');
          _gone(photo, nav);
        }
    }
  }

  /// Back to the library; the viewer closes and the trash page updates.
  Future<void> _restore() async {
    final trash = ref.read(trashGoneProvider.notifier);
    final nav = Navigator.of(context);
    try {
      await trash.restore({_photo.id});
    } on Object {
      if (mounted) showFailed(context, 'restore it');
      return;
    }
    if (!mounted) return;
    // The note lives above every screen, so it stays after the viewer closes.
    showNote(context, 'restored to your library');
    nav.pop();
  }

  Future<void> _deleteForGood() async {
    final sure = await confirmDanger(
      context,
      title: 'delete for good',
      text: 'This photo is removed from the Pi and can\'t be brought back.',
      button: 'delete for good',
    );
    if (!sure || !mounted) return;
    final trash = ref.read(trashGoneProvider.notifier);
    final nav = Navigator.of(context);
    try {
      await trash.deleteForGood({_photo.id});
    } on Object {
      if (mounted) showFailed(context, 'delete it for good');
      return;
    }
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    final photo = _photo;
    final favorite = ref.watch(favoritesProvider).contains(photo.id);

    // Photos in the same month (for "photo 7 of 14") and the same day (dots).
    final monthPhotos = _photos.where((p) => p.takenAt.year == photo.takenAt.year && p.takenAt.month == photo.takenAt.month).toList();
    final dayPhotos = _photos
        .where((p) => p.takenAt.year == photo.takenAt.year && p.takenAt.month == photo.takenAt.month && p.takenAt.day == photo.takenAt.day)
        .toList()
      ..sort((a, b) => a.takenAt.compareTo(b.takenAt));
    // Counted oldest first, like frames on a roll.
    final posInMonth = monthPhotos.length - monthPhotos.indexOf(photo);
    // The photo's cluster in the graph; the month stands in when it has none.
    // With the graph off, no cluster link (and the graph isn't loaded).
    final cluster = ref.watch(settingsProvider.select((s) => s.graphOn)) ? ref.watch(graphProvider).value?.clusterOf(photo.id) : null;
    final all = ref.watch(photosProvider).value ?? _photos;
    final linkText = cluster != null
        ? '${cluster.label} · photo ${cluster.photoIds.indexOf(photo.id) + 1} of ${cluster.size} ›'
        : '${MonthGroup(year: photo.takenAt.year, month: photo.takenAt.month, photos: const []).label(now)} · photo $posInMonth of ${monthPhotos.length}';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        backgroundColor: c.background,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top bar: back, date and time, more.
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                child: Row(
                  children: [
                    _IconButton(
                      label: 'back',
                      onTap: () => Navigator.of(context).maybePop(),
                      child: PhloxIcon(PhloxIconKind.back, color: c.ink),
                    ),
                    Expanded(
                      child: Text(viewerDate(photo.takenAt, now), textAlign: TextAlign.center, style: PhloxText.mono(12, color: c.muted)),
                    ),
                    _IconButton(
                      label: 'more',
                      onTap: _more,
                      child: PhloxIcon(PhloxIconKind.more, color: c.ink),
                    ),
                  ],
                ),
              ),
              // The prints.
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  final printW = min(318.0, box.maxWidth - 72);
                  final controller = _controllerFor((printW + 18) / box.maxWidth);
                  return PageView.builder(
                    controller: controller,
                    itemCount: _photos.length,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (context, i) => AnimatedBuilder(
                      animation: controller,
                      builder: (context, child) {
                        // Neighbors sit a little lower and smaller, like prints on a table.
                        final page = controller.position.haveDimensions ? controller.page ?? _index.toDouble() : _index.toDouble();
                        final d = min(1.0, (page - i).abs());
                        return Transform.translate(
                          offset: Offset(0, 12 * d),
                          child: Transform.scale(scale: 1 - 0.04 * d, child: child),
                        );
                      },
                      // Prints rest on the bottom of their area, so the details always
                      // sit right under them; wide photos leave room above instead.
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: _Print(
                          photo: _photos[i],
                          frame: _photos.length - i,
                          maxWidth: printW,
                          maxHeight: box.maxHeight - 24,
                          onTap: () => _openFull(_photos[i]),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              // Cluster link and camera details.
              Padding(
                padding: const EdgeInsets.fromLTRB(36, 10, 36, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      button: true,
                      child: Pressable(
                        behavior: HitTestBehavior.opaque,
                        onTap: cluster == null
                            ? null
                            : () {
                                final byId = {for (final p in all) p.id: p};
                                openCluster(context, cluster, [for (final id in cluster.photoIds.reversed) ?byId[id]]);
                              },
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 36),
                          child: Row(
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.ink, width: 1.5)),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  linkText,
                                  style: PhloxText.sans(16, color: c.ink),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(photo.detailsLine, style: PhloxText.mono(11, color: c.muted).copyWith(height: 1.5)),
                    if (!widget.inTrash) _BackupLine(photo: photo),
                  ],
                ),
              ),
              // That day's photos as dots on a thread.
              Padding(
                padding: const EdgeInsets.fromLTRB(36, 22, 36, 22),
                child: _DayThread(
                  photos: dayPhotos,
                  current: photo,
                  onPick: (p) => _goTo(_photos.indexOf(p)),
                ),
              ),
              if (widget.inTrash)
                _TrashActions(onRestore: _restore, onDelete: _deleteForGood)
              else
                _Actions(
                  favorite: favorite,
                  onFavorite: () => ref.read(favoritesProvider.notifier).toggle(photo.id),
                  onOther: _act,
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openFull(Photo photo) {
    Navigator.of(context).push(PageRouteBuilder(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 240),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, _, _) => _FullPhoto(photo: photo),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
    ));
  }
}

/// One phone photo's backup record, as it changes (none in previews).
final _phoneRecordProvider = StreamProvider.autoDispose.family<PhoneAsset?, String>((ref, id) => ref.watch(phoneDbProvider).watchOne(id));

/// Backed up or not, as in the grid; for a photo not backed up yet, a
/// button to send it now, ahead of the rest.
class _BackupLine extends ConsumerWidget {
  const _BackupLine({required this.photo});

  final Photo photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PhloxColors.of(context);
    Widget line(String text, Color dot, {String? action, VoidCallback? onTap}) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Row(
            children: [
              Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: dot)),
              const SizedBox(width: 8),
              Flexible(child: Text(text, style: PhloxText.mono(11, color: c.muted), overflow: TextOverflow.ellipsis)),
              if (action != null)
                Semantics(
                  button: true,
                  child: Pressable(
                    behavior: HitTestBehavior.opaque,
                    onTap: onTap,
                    child: Padding(padding: const EdgeInsets.fromLTRB(12, 10, 0, 10), child: Text(action, style: PhloxText.mono(11, color: c.accent))),
                  ),
                ),
            ],
          ),
        );
    if (photo.backedUp) return line('backed up', c.accent);
    final record = ref.watch(_phoneRecordProvider(photo.id)).value;
    final status = ref.watch(backupStatusProvider);
    void backUp() => ref.read(backupStatusProvider.notifier).backUpNow(photo.id);
    if (record?.state == BackupState.uploaded || record?.state == BackupState.onServer) return line('backed up', c.accent);
    if (status.uploadingIds.contains(photo.id)) return line('backing up…', c.dotLater);
    if (record?.state == BackupState.failed) return line("couldn't back up${record?.error == null ? '' : ' · ${record!.error}'}", c.danger, action: 'try again', onTap: backUp);
    final why = status.waitingFor;
    return line(why == null ? 'not backed up yet' : 'not backed up yet · waiting for $why', c.dotLater, action: 'back up now', onTap: backUp);
  }
}

class _IconButton extends StatelessWidget {
  const _IconButton({required this.label, required this.onTap, required this.child});

  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(width: 48, height: 48, child: Center(child: child)),
      ),
    );
  }
}

/// One photo as a print: paper border, photo, then a strip with the frame
/// number and time. Sized to the photo's shape so nothing is cropped.
class _Print extends StatelessWidget {
  const _Print({required this.photo, required this.frame, required this.maxWidth, required this.maxHeight, required this.onTap});

  final Photo photo;
  final int frame;
  final double maxWidth;
  final double maxHeight;
  final VoidCallback onTap;

  static const _pad = 10.0;
  static const _strip = 40.0;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final maxPhotoW = maxWidth - 2 * _pad;
    final maxPhotoH = max(80.0, maxHeight - _pad - _strip);
    var w = maxPhotoW;
    var h = w / photo.aspectRatio;
    if (h > maxPhotoH) {
      h = maxPhotoH;
      w = h * photo.aspectRatio;
    }
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final printed = ResizeImage(photo.big, width: (w * dpr).round(), policy: ResizeImagePolicy.fit);
    if (photo.preview != null) ShownThumbs.note('print:${photo.id}', printed);
    return Semantics(
      image: true,
      label: 'photo, ${viewerDate(photo.takenAt, DateTime.now())}',
      child: Pressable(
        dim: 0.15,
        scale: 1,
        onTap: onTap,
        child: Container(
          width: w + 2 * _pad,
          padding: const EdgeInsets.fromLTRB(_pad, _pad, _pad, 0),
          decoration: BoxDecoration(color: c.paper, border: Border.all(color: c.paperEdge)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Hero(
                tag: heroTag(photo),
                // The small picture at once, the screen-sized one over it
                // when it arrives.
                child: SizedBox(
                  width: w,
                  height: h,
                  child: Stack(fit: StackFit.expand, children: [
                    // The grid's copy is already in memory: on screen at once.
                    if (ShownThumbs.of(photo.id) case final shown?) Image(image: shown, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => const SizedBox.shrink()),
                    RetryImage(image: ResizeImage(photo.image, width: (w * dpr).round(), policy: ResizeImagePolicy.fit)),
                    if (photo.preview != null)
                      Image(
                        image: printed,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        frameBuilder: (context, child, frame, sync) => AnimatedOpacity(opacity: sync || frame != null ? 1 : 0, duration: const Duration(milliseconds: 200), child: child),
                      ),
                    if (photo.isVideo) const Center(child: PhloxIcon(PhloxIconKind.play, size: 40, color: Colors.white)),
                  ]),
                ),
              ),
              SizedBox(
                height: _strip,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(frame.toString().padLeft(4, '0'), style: PhloxText.mono(11, color: PhloxColors.paperText)),
                    Text(_time(photo.takenAt), style: PhloxText.mono(11, color: PhloxColors.paperText)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The day's photos, oldest on the left. The current one is a big knot;
/// earlier ones are small ink dots, later ones small faint dots.
class _DayThread extends StatelessWidget {
  const _DayThread({required this.photos, required this.current, required this.onPick});

  final List<Photo> photos;
  final Photo current;
  final ValueChanged<Photo> onPick;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final ci = photos.indexOf(current);
    return SizedBox(
      height: 24,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(left: 0, right: 0, top: 11.5, height: 1, child: ColoredBox(color: c.thread)),
          Row(
            mainAxisAlignment: photos.length == 1 ? MainAxisAlignment.center : MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < photos.length; i++)
                Semantics(
                  button: true,
                  label: 'photo ${i + 1} of ${photos.length} that day',
                  selected: i == ci,
                  child: Pressable(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onPick(photos[i]),
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: i == ci ? 11 : 5,
                          height: i == ci ? 11 : 5,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: i <= ci ? c.ink : c.dotLater),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.favorite, required this.onFavorite, required this.onOther});

  final bool favorite;
  final VoidCallback onFavorite;
  final ValueChanged<String> onOther;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    Widget action(String label, VoidCallback onTap, {Widget? icon, bool active = false}) => Semantics(
          button: true,
          child: Pressable(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[icon, const SizedBox(width: 6)],
                  Text(label, style: PhloxText.sans(14, color: active ? c.ink : c.muted)),
                ],
              ),
            ),
          ),
        );

    return DecoratedBox(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              action(
                'favorite',
                onFavorite,
                active: favorite,
                icon: PhloxIcon(favorite ? PhloxIconKind.heartFilled : PhloxIconKind.heart, size: 16, color: favorite ? c.accent : c.muted),
              ),
              action('share', () => onOther('share')),
              action('album', () => onOther('album')),
              action('save', () => onOther('save')),
              action('delete', () => onOther('trash')),
            ],
          ),
        ),
      ),
    );
  }
}

/// The actions for a photo in the trash.
class _TrashActions extends StatelessWidget {
  const _TrashActions({required this.onRestore, required this.onDelete});

  final VoidCallback onRestore;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    Widget action(String label, Color color, VoidCallback onTap) => Semantics(
          button: true,
          child: Pressable(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Center(child: Text(label, style: PhloxText.sans(14, color: color))),
            ),
          ),
        );
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              action('restore', c.ink, onRestore),
              action('delete for good', c.danger, onDelete),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tap a print to see the photo edge to edge, with pinch to zoom.
class _FullPhoto extends StatelessWidget {
  const _FullPhoto({required this.photo});

  final Photo photo;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          onTap: () => Navigator.of(context).maybePop(),
          child: photo.isVideo
              // Only the picture flies in: a player inside the Hero would be
              // built again for the flight and after it (three players, the
              // real one starting late). The player sits on top from the
              // start and covers the picture once it plays.
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(child: Hero(tag: heroTag(photo), child: Image(image: photo.big, fit: BoxFit.contain, gaplessPlayback: true))),
                    VideoView(video: photo),
                  ],
                )
              : InteractiveViewer(
                  maxScale: 5,
                  child: Center(
                    child: Hero(tag: heroTag(photo), child: _Sharpening(photo: photo)),
                  ),
                ),
        ),
      ),
    );
  }
}

/// The full-screen photo: the smaller copies already in memory first, the
/// full one over them as it arrives, so it never starts black.
class _Sharpening extends StatelessWidget {
  const _Sharpening({required this.photo});

  final Photo photo;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final w = size.width;
    final h = w / photo.aspectRatio;
    final box = h > size.height ? Size(size.height * photo.aspectRatio, size.height) : Size(w, h);
    Widget layer(ImageProvider image) => Image(image: image, fit: BoxFit.contain, gaplessPlayback: true, errorBuilder: (_, _, _) => const SizedBox.shrink());
    return SizedBox.fromSize(
      size: box,
      child: Stack(fit: StackFit.expand, children: [
        if (ShownThumbs.of(photo.id) case final shown?) layer(shown),
        if (ShownThumbs.of('print:${photo.id}') case final printed?) layer(printed),
        layer(photo.big),
      ]),
    );
  }
}
