import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/thread_colors.dart';
import '../../core/theme/thread_theme.dart';
import '../../core/widgets/thread_widgets.dart';
import '../../data/providers.dart';

/// Asks for a new album's name. Null when cancelled.
Future<String?> askAlbumName(BuildContext context) async {
  final text = TextEditingController();
  final name = await showThreadSheet<String>(
    context,
    title: 'new album',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LineField(controller: text, autofocus: true, hint: 'summer trip', onSubmitted: (v) => Navigator.of(context).pop(v)),
        const SizedBox(height: 18),
        PrimaryButton(label: 'make album', onTap: () => Navigator.of(context).pop(text.text)),
      ],
    ),
  );
  text.dispose();
  final t = name?.trim();
  return t == null || t.isEmpty ? null : t;
}

/// Makes a new album, empty or with [photoIds]. Shows what happened.
Future<void> createAlbum(BuildContext context, WidgetRef ref, {Set<String> photoIds = const {}}) async {
  final name = await askAlbumName(context);
  if (name == null || !context.mounted) return;
  try {
    await ref.read(collectionsSourceProvider).createAlbum(name, photoIds);
    if (context.mounted) showNote(context, 'made $name');
  } on Object {
    if (context.mounted) showNote(context, "couldn't make the album. is the pi reachable?");
  }
}

/// Picks an album to add photos to, or makes a new one.
Future<void> addToAlbum(BuildContext context, WidgetRef ref, Set<String> photoIds) async {
  final albums = ref.read(collectionsProvider).value?.albums ?? const [];
  final c = ThreadColors.of(context);
  final picked = await showThreadSheet<String>(
    context,
    title: 'add to album',
    builder: (context) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
      child: ListView(
        shrinkWrap: true,
        children: [
          _Row(text: '+ new album', color: c.accent, onTap: () => Navigator.of(context).pop('')),
          for (final a in albums) _Row(text: a.name, note: '${a.photos.length}', color: c.ink, onTap: () => Navigator.of(context).pop(a.id)),
        ],
      ),
    ),
  );
  if (picked == null || !context.mounted) return;
  if (picked.isEmpty) return createAlbum(context, ref, photoIds: photoIds);
  final name = albums.firstWhere((a) => a.id == picked).name;
  try {
    await ref.read(collectionsSourceProvider).addToAlbum(picked, photoIds);
    if (context.mounted) showNote(context, 'added to $name');
  } on Object {
    if (context.mounted) showNote(context, "couldn't add it. is the pi reachable?");
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.text, required this.color, required this.onTap, this.note});

  final String text;
  final String? note;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = ThreadColors.of(context);
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 52,
          child: Row(children: [
            Expanded(child: Text(text, style: ThreadText.sans(17, color: color))),
            if (note != null) Text(note!, style: ThreadText.mono(12, color: c.muted)),
          ]),
        ),
      ),
    );
  }
}
