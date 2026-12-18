import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/thread_theme.dart';
import 'data/settings/settings.dart';
import 'features/setup/setup_flow.dart';
import 'features/shell/app_shell.dart';

class ThreadApp extends ConsumerWidget {
  const ThreadApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setupDone = ref.watch(settingsProvider.select((s) => s.setupDone));
    return MaterialApp(
      title: 'Thread',
      debugShowCheckedModeBanner: false,
      theme: ThreadTheme.light(),
      darkTheme: ThreadTheme.dark(),
      themeMode: ThemeMode.system, // follows the phone
      // First launch (or after signing out): setup. Otherwise the tabs.
      home: setupDone ? const AppShell() : const SetupFlow(),
    );
  }
}
