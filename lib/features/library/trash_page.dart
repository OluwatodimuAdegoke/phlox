import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/phlox_colors.dart';
import '../../core/theme/phlox_theme.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../../data/providers.dart';
import '../photos/photo_set_page.dart';
import '../../core/widgets/pressable.dart';

/// "deleted for good after 30 days": the server's setting; null until
/// it's known.
String? deletedAfter(int? days) => days == null || days <= 0 ? null : 'deleted for good after ${days == 1 ? '1 day' : '$days days'}';

Future<void> openTrash(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TrashPage()));

/// The trash: its photos, "empty trash" at the top, and photos that open
/// with restore and delete for good.
class TrashPage extends ConsumerWidget {
  const TrashPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PhloxColors.of(context);
    final photos = ref.watch(trashPhotosProvider);
    final n = photos.length;
    final days = ref.watch(trashDaysProvider);
    return PhotoSetPage(
      title: 'trash',
      subtitle: [n == 1 ? '1 photo' : '$n photos', ?deletedAfter(days)].join(' · '),
      photos: photos,
      empty: 'trash is empty',
      inTrash: true,
      action: n == 0
          ? null
          : Semantics(
              button: true,
              child: Pressable(
                behavior: HitTestBehavior.opaque,
                onTap: () async {
                  final sure = await confirmDanger(
                    context,
                    title: 'empty trash',
                    text: n == 1
                        ? "Delete 1 photo for good? It's removed from the Pi and can't be brought back."
                        : "Delete $n photos for good? They're removed from the Pi and can't be brought back.",
                    button: 'empty trash',
                  );
                  if (!sure || !context.mounted) return;
                  try {
                    await ref.read(trashGoneProvider.notifier).deleteForGood({for (final p in photos) p.id});
                  } on Object {
                    if (context.mounted) showFailed(context, 'empty the trash');
                    return;
                  }
                  if (context.mounted) showNote(context, 'trash emptied');
                },
                child: SizedBox(
                  height: 48,
                  child: Center(child: Text('empty trash', style: PhloxText.mono(12, color: c.danger))),
                ),
              ),
            ),
    );
  }
}
