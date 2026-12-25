import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/phlox_colors.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

enum _Where { pi, piAndPhone }

/// Moves photos to the Pi's trash, offering to put the phone's own copies
/// in its recycle bin too. Always asks first, and says when the phone has
/// no copy (so there's nothing to choose there).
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

  final _Where where;
  {
    final what = photos.length == 1 ? (photos.first.isVideo ? 'this video' : 'this photo') : '${photos.length} photos';
    final picked = await showPhloxSheet<_Where>(
      context,
      title: onPi.isEmpty ? 'delete $what from the phone?' : 'move $what to trash?',
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (copies.isNotEmpty)
            SheetOption(
              // Only on the phone (not backed up yet): there's no server copy.
              text: onPi.isEmpty ? 'delete from the phone' : 'trash on the server and the phone',
              note: onPi.isEmpty ? "not backed up yet · goes to the phone's recycle bin" : "phone copies go to the phone's recycle bin",
              color: c.danger,
              onTap: () => Navigator.of(context).pop(_Where.piAndPhone),
            ),
          if (onPi.isNotEmpty)
            SheetOption(
              text: copies.isEmpty ? 'move to trash' : 'trash on the server only',
              note: copies.isEmpty ? '${photos.length == 1 ? 'not' : 'none'} on this phone · restorable from library › trash' : 'the phone keeps its copies',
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
  final removed = ref.read(removedNowProvider.notifier);
  // The phone first: Android's "allow" comes up right away.
  var fromPhone = 0;
  try {
    if (where == _Where.piAndPhone) {
      fromPhone = await source.trashPhoneCopies([for (final p in photos) if (copies.contains(p.id)) p]);
      // Only-on-the-phone photos leave the library once deleted there.
      if (fromPhone > 0) gone.addAll([for (final p in photos) if (!p.backedUp) p.id]);
    }
    // Off the screen now; back if the server says no.
    removed.add({...gone, ...onPi});
    if (onPi.isNotEmpty) {
      try {
        await source.trash(onPi);
      } on Object {
        removed.undo(onPi);
        rethrow;
      }
      gone.addAll(onPi);
      ref.read(trashGoneProvider.notifier).trashedAgain(onPi);
    }
    if (context.mounted) {
      final kept = where == _Where.pi && phoneOnly > 0 ? ' · $phoneOnly only on the phone kept' : '';
      final phone = where == _Where.piAndPhone ? (fromPhone > 0 ? ' · $fromPhone phone ${fromPhone == 1 ? 'copy' : 'copies'} in its recycle bin' : ' · phone copies kept') : '';
      final restore = phone.isEmpty && kept.isEmpty ? ' · restore from library › trash' : '';
      showNote(context, onPi.isEmpty ? (fromPhone > 0 ? 'deleted from the phone' : 'nothing was deleted') : 'moved to trash$phone$kept$restore');
    }
  } on Object {
    if (!context.mounted) return gone;
    if (fromPhone > 0 && onPi.isNotEmpty) {
      // The phone part happened; say so, and that the server copies stay.
      final phone = fromPhone == 1 ? 'phone copy is' : '$fromPhone phone copies are';
      final (left, again) = onPi.length == 1 ? ('it stays', 'it') : ('they stay', 'them');
      showNote(context, "$phone in its recycle bin · couldn't reach the server, so $left there. trash $again again later", long: true);
    } else {
      showFailed(context, 'move ${photos.length == 1 ? 'it' : 'them'} to trash');
    }
  }
  return gone;
}
