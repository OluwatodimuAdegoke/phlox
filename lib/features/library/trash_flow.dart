import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/phlox_colors.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

enum _Where { pi, piAndPhone }

/// Moves photos to the Pi's trash, offering to put the phone's own copies
/// in its recycle bin too. Asks first unless it's one photo with no copy
/// on the phone (that one is just restorable from the trash).
///
/// Returns the ids that left the library: trashed on the Pi, or (only on
/// the phone) deleted there. Empty when nothing was done.
Future<Set<String>> trashPhotos(BuildContext context, WidgetRef ref, List<Photo> photos) async {
  if (photos.isEmpty) return const {};
  final source = ref.read(collectionsSourceProvider);
  final c = PhloxColors.of(context);
  final copies = await source.withPhoneCopy(photos);
  final onPi = {for (final p in photos) if (p.backedUp) p.id};
  final phoneOnly = photos.length - onPi.length;
  if (!context.mounted) return const {};

  var where = _Where.pi;
  if (photos.length > 1 || copies.isNotEmpty) {
    final what = photos.length == 1 ? (photos.first.isVideo ? 'this video' : 'this photo') : '${photos.length} photos';
    final picked = await showPhloxSheet<_Where>(
      context,
      title: 'move $what to trash?',
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (copies.isNotEmpty)
            SheetOption(
              text: 'trash on the pi and the phone',
              note: "phone copies go to the phone's recycle bin",
              color: c.danger,
              onTap: () => Navigator.of(context).pop(_Where.piAndPhone),
            ),
          if (onPi.isNotEmpty)
            SheetOption(
              text: copies.isEmpty ? 'move to trash' : 'trash on the pi only',
              note: copies.isEmpty ? 'restore it from library › trash' : 'the phone keeps its copies',
              color: copies.isEmpty ? c.danger : null,
              onTap: () => Navigator.of(context).pop(_Where.pi),
            ),
        ],
      ),
    );
    if (picked == null) return const {};
    where = picked;
  }

  final gone = <String>{};
  try {
    if (onPi.isNotEmpty) {
      await source.trash(onPi);
      gone.addAll(onPi);
    }
    var fromPhone = 0;
    if (where == _Where.piAndPhone) {
      fromPhone = await source.trashPhoneCopies([for (final p in photos) if (copies.contains(p.id)) p]);
      // Only-on-the-phone photos leave the library once deleted there.
      if (fromPhone > 0) gone.addAll([for (final p in photos) if (!p.backedUp) p.id]);
    }
    ref.read(removedNowProvider.notifier).add(gone);
    if (context.mounted) {
      final kept = where == _Where.pi && phoneOnly > 0 ? ' · $phoneOnly only on the phone kept' : '';
      final phone = where == _Where.piAndPhone ? (fromPhone > 0 ? ' · $fromPhone phone ${fromPhone == 1 ? 'copy' : 'copies'} in its recycle bin' : ' · phone copies kept') : '';
      final restore = phone.isEmpty && kept.isEmpty ? ' · restore from library › trash' : '';
      showNote(context, onPi.isEmpty ? (fromPhone > 0 ? 'deleted from the phone' : 'nothing was deleted') : 'moved to trash$phone$kept$restore');
    }
  } on Object {
    if (context.mounted) showFailed(context, 'move ${photos.length == 1 ? 'it' : 'them'} to trash');
  }
  return gone;
}
