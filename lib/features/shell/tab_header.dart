import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/thread_widgets.dart';
import '../../data/providers.dart';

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
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {}, // settings screen comes in step 6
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
            onTap: () {}, // backup screen comes in step 6
          ),
        ),
      ],
    );
  }
}
