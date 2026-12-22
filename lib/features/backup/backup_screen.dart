import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/phlox_colors.dart';
import '../../core/theme/phlox_theme.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/settings/settings.dart';
import '../../core/widgets/pressable.dart';

Future<void> openBackup(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BackupScreen()));

/// "IMG_20261216_140212.jpg": the name the camera gives a photo.
String cameraFileName(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return 'IMG_${t.year}${two(t.month)}${two(t.day)}_${two(t.hour)}${two(t.minute)}${two(t.second)}.jpg';
}

/// 1982 -> "1,982".
String thousands(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

/// The backup: a big count, the file uploading now, the queue, totals,
/// folders to back up, and pause.
class BackupScreen extends ConsumerWidget {
  const BackupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PhloxColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final b = ref.watch(backupStatusProvider);
    final backup = ref.read(backupStatusProvider.notifier);
    final up = b.uploading;
    String two(int n) => n.toString().padLeft(2, '0');

    String nextUp() {
      final parts = [
        if (b.nextPhotos > 0) '${b.nextPhotos} ${b.nextPhotos == 1 ? 'photo' : 'photos'}',
        if (b.nextVideos > 0) '${b.nextVideos} ${b.nextVideos == 1 ? 'video' : 'videos'}',
      ];
      return parts.isEmpty ? 'nothing' : parts.join(' · ');
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: c.background,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              const SubpageHeader('backup'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      label: '${b.done} of ${b.total} backed up',
                      excludeSemantics: true,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text('${b.done}', style: PhloxText.sans(72, weight: FontWeight.w500, color: c.ink, letterSpacing: -2.9).copyWith(height: 1)),
                          const SizedBox(width: 8),
                          Text('/ ${b.total}', style: PhloxText.sans(28, color: c.muted)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      !b.running
                          ? 'paused · resume to carry on'
                          : b.waitingFor != null
                              ? 'waiting for ${b.waitingFor} · ${b.network}'
                              : ['uploading over ${b.network}', if (b.route.isNotEmpty) b.route].join(' · '),
                      style: PhloxText.mono(11, color: c.muted),
                    ),
                    const SizedBox(height: 12),
                    _Bar(progress: b.progress, height: 4, color: c.accent),
                  ],
                ),
              ),
              // One row per file going up (up to 3 photos, or one video).
              if (b.running && b.uploadingFiles.length > 1)
                for (final f in b.uploadingFiles)
                  _UploadRow(photo: f.photo, name: f.name, progress: f.progress, sizeBytes: f.sizeBytes)
              else if (up != null && b.running)
                _UploadRow(photo: up, name: b.uploadingName ?? cameraFileName(up.takenAt), progress: b.uploadProgress, sizeBytes: up.sizeBytes),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: Stack(
                  children: [
                    Positioned(left: 5, top: 0, bottom: 0, child: SizedBox(width: 1, child: ColoredBox(color: c.thread))),
                    Column(
                      children: [
                        _QueueRow(knot: c.accent, title: 'next up', value: nextUp()),
                        if (b.failed > 0)
                          _QueueRow(
                            knot: c.danger,
                            title: '${b.failed} failed',
                            note: b.failReason,
                            action: 'retry',
                            onAction: backup.retry,
                          ),
                        _QueueRow(knot: c.ink, title: 'uploaded today', value: '${b.doneToday}'),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: Row(
                  children: [
                    _Total(value: thousands(b.onServer), label: 'on server'),
                    _Total(value: thousands(b.phoneOnly), label: 'phone only'),
                    _Total(value: b.lastFinished == null ? '–' : '${two(b.lastFinished!.hour)}:${two(b.lastFinished!.minute)}', label: 'last finished'),
                  ],
                ),
              ),
              const _Space(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionLabel('folders to back up', top: 20),
                    const FolderSwitches(),
                    const SizedBox(height: 16),
                    OutlineButton(label: b.running ? 'pause backup' : 'resume backup', onTap: b.running ? backup.pause : backup.resume),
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

/// How full the server is: a bar, used and free, and your quota.
class _Space extends ConsumerWidget {
  const _Space();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PhloxColors.of(context);
    ref.listen(serverSpaceProvider, (_, now) {
      final fresh = now.value;
      if (fresh != null) ref.read(lastServerSpaceProvider.notifier).set(fresh);
    });
    final space = ref.watch(serverSpaceProvider).value ?? ref.watch(lastServerSpaceProvider);
    if (space == null) return const SizedBox.shrink();
    final quota = space.quota;
    final nearlyFull = space.fraction > 0.9 || (quota != null && (space.quotaUsed ?? 0) > quota * 0.9);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Semantics(
        label: 'server storage: ${bytesText(space.used)} used of ${bytesText(space.total)}',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('server storage', style: PhloxText.mono(11, color: c.muted))),
                Text('${bytesText(space.free)} free of ${bytesText(space.total)}', style: PhloxText.mono(11, color: nearlyFull ? c.danger : c.muted)),
              ],
            ),
            const SizedBox(height: 8),
            _Bar(progress: space.fraction, height: 4, color: nearlyFull ? c.danger : c.ink),
            if (quota != null) ...[
              const SizedBox(height: 6),
              Text('your quota · ${bytesText(space.quotaUsed ?? 0)} of ${bytesText(quota)}', style: PhloxText.mono(11, color: c.muted)),
            ],
          ],
        ),
      ),
    );
  }
}

/// A file going up: its thumbnail, name, and how far along it is.
class _UploadRow extends StatelessWidget {
  const _UploadRow({required this.photo, required this.name, required this.progress, this.sizeBytes});
  final Photo? photo;
  final String name;
  final double progress;
  final int? sizeBytes;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final p = photo;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox.square(
              dimension: 44,
              child: p == null ? ColoredBox(color: c.thread) : Image(image: ResizeImage(p.image, width: (44 * MediaQuery.devicePixelRatioOf(context) * p.aspectRatio).round()), fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: PhloxText.mono(12, color: c.ink), overflow: TextOverflow.ellipsis),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(child: _Bar(progress: progress, height: 2, color: c.ink)),
                    const SizedBox(width: 8),
                    Text(
                      [if (sizeBytes != null) '${(sizeBytes! / 1e6).toStringAsFixed(1)}\u00a0mb', '${(progress * 100).round()}%'].join(' · '),
                      style: PhloxText.mono(11, color: c.muted),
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

class _Bar extends StatelessWidget {
  const _Bar({required this.progress, required this.height, required this.color});

  final double progress;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(child: ColoredBox(color: PhloxColors.of(context).line)),
          Positioned.fill(
            child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: progress.clamp(0, 1), child: ColoredBox(color: color)),
          ),
        ],
      ),
    );
  }
}

class _QueueRow extends StatelessWidget {
  const _QueueRow({required this.knot, required this.title, this.value, this.note, this.action, this.onAction});

  final Color knot;
  final String title;
  final String? value;
  final String? note;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return Row(
      children: [
        SizedBox(width: 26, child: Align(alignment: Alignment.centerLeft, child: Knot(size: 11, color: knot))),
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 46),
              child: Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: title),
                        if (note != null && note!.isNotEmpty) TextSpan(text: ' · $note', style: PhloxText.mono(11, color: c.danger)),
                      ]),
                      style: PhloxText.sans(15, color: c.ink),
                    ),
                  ),
                  if (value != null) Text(value!, style: PhloxText.mono(12, color: c.muted)),
                  if (action != null)
                    Semantics(
                      button: true,
                      child: Pressable(
                        behavior: HitTestBehavior.opaque,
                        onTap: onAction,
                        child: SizedBox(
                          height: 44,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: Center(child: Text(action!, style: PhloxText.mono(12, color: c.accent))),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: PhloxText.sans(20, weight: FontWeight.w500, color: c.ink)),
          Text(label, style: PhloxText.mono(11, color: c.muted)),
        ],
      ),
    );
  }
}

/// A switch for each phone folder with photos in it.
class FolderSwitches extends ConsumerStatefulWidget {
  const FolderSwitches({super.key});

  @override
  ConsumerState<FolderSwitches> createState() => _FolderSwitchesState();
}

class _FolderSwitchesState extends ConsumerState<FolderSwitches> {
  // Back from Android's settings (or the camera): folders may have changed.
  late final _life = AppLifecycleListener(onResume: () => ref.invalidate(phoneFoldersProvider));

  @override
  void initState() {
    super.initState();
    _life; // start listening
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final s = ref.watch(settingsProvider);
    Widget note(String text) => SizedBox(height: 48, child: Align(alignment: Alignment.centerLeft, child: Text(text, style: PhloxText.mono(12, color: c.muted))));
    return switch (ref.watch(phoneFoldersProvider)) {
      AsyncData(value: final folders) when folders.isEmpty => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            note('no folders yet · phlox needs to see your photos'),
            OutlineButton(
              label: 'allow photos and videos',
              expand: false,
              onTap: () async {
                final media = ref.read(phoneMediaProvider);
                // Android only asks twice; after that, its settings page.
                if (await media.askPhotos() == MediaAccess.no) await media.openAppSettings();
                ref.invalidate(phoneFoldersProvider);
              },
            ),
          ],
        ),
      AsyncData(value: final folders) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final f in folders)
              SettingRow(
                title: f.name,
                subtitle: folderNote(f, folders, thousands(f.count)),
                trailing: PhloxSwitch(
                  label: 'back up ${f.name}',
                  value: s.backsUp(f),
                  onChanged: (on) => ref.read(settingsProvider.notifier).update((s) => s.withFolder(folders, f, on)),
                ),
              ),
          ],
        ),
      AsyncError() => const StatusLine(text: "couldn't read the phone's folders", ok: false),
      _ => note('looking at your folders…'),
    };
  }
}
