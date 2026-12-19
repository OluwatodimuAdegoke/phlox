import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/thread_theme.dart';
import 'data/connection.dart';
import 'data/library/live_library.dart';
import 'data/settings/settings.dart';
import 'features/setup/setup_flow.dart';
import 'features/shell/app_shell.dart';

class ThreadApp extends ConsumerWidget {
  const ThreadApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setupDone = ref.watch(settingsProvider.select((s) => s.setupDone));
    final ended = setupDone && ref.watch(connectionProvider.select((c) => c.sessionEnded));
    // Keeps the library copy up to date while signed in (the real one only).
    if (setupDone && !ended && ref.watch(liveLibraryProvider)) ref.watch(libraryKeeperProvider);
    return MaterialApp(
      title: 'Thread',
      debugShowCheckedModeBanner: false,
      theme: ThreadTheme.light(),
      darkTheme: ThreadTheme.dark(),
      themeMode: ThemeMode.system, // follows the phone
      // First launch (or after signing out): setup. If the server ended the
      // login: just sign in again. Otherwise the tabs.
      home: !setupDone
          ? const SetupFlow()
          : ended
              ? const SetupFlow.signInAgain()
              : const AppShell(),
    );
  }
}
