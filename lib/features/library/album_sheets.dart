import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/thread_colors.dart';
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
  disposeAfterSheet(text);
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
    if (context.mounted) showFailed(context, 'make the album');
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
          SheetOption(text: '+ new album', color: c.accent, onTap: () => Navigator.of(context).pop('')),
          for (final a in albums) SheetOption(text: a.name, count: '${a.photos.length}', onTap: () => Navigator.of(context).pop(a.id)),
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
    if (context.mounted) showFailed(context, 'add it');
  }
}
