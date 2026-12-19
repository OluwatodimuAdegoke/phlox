import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/thread_widgets.dart';
import '../../data/providers.dart';
import '../backup/backup_screen.dart';
import '../settings/settings_screen.dart';
import '../../core/widgets/pressable.dart';

/// The top of the Photos and Library tabs: the title, settings, and the
/// backup line under it.
class TabHeader extends ConsumerWidget {
  const TabHeader(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final backup = ref.watch(backupStatusProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 0),
          child: Row(
            children: [
              Expanded(child: PageTitle(title)),
              Semantics(
                button: true,
                label: 'settings',
                child: Pressable(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => openSettings(context),
                  child: const SizedBox(width: 48, height: 48, child: Center(child: SettingsIcon())),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: BackupLine(
            progress: backup.progress,
            label: backup.label,
            trailing: backup.network,
            onTap: () => openBackup(context),
          ),
        ),
      ],
    );
  }
}
