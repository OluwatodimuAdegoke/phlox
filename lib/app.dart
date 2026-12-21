import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/phlox_theme.dart';
import 'data/connection.dart';
import 'data/library/live_library.dart';
import 'data/providers.dart';
import 'data/settings/settings.dart';
import 'features/backup/backup_screen.dart';
import 'features/setup/setup_flow.dart';
import 'features/shell/app_shell.dart';

class PhloxApp extends ConsumerStatefulWidget {
  const PhloxApp({super.key});

  @override
  ConsumerState<PhloxApp> createState() => _PhloxAppState();
}

class _PhloxAppState extends ConsumerState<PhloxApp> {
  /// A tapped notification says which screen to open (MainActivity.kt).
  static const _opener = MethodChannel('phlox/open');
  final _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    _opener.setMethodCallHandler((call) async {
      if (call.method == 'open') _open(call.arguments as String?);
    });
    // Phlox started from a notification.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Fresh server storage numbers for the backup screen.
      if (mounted && ref.read(settingsProvider).setupDone) ref.read(lastServerSpaceProvider.notifier).refresh();
      try {
        _open(await _opener.invokeMethod<String>('initial'));
      } on MissingPluginException {
        // Tests: no Android side.
      }
    });
  }

  @override
  void dispose() {
    _opener.setMethodCallHandler(null);
    super.dispose();
  }

  /// Opens the backup screen over the tabs, once (not during setup).
  void _open(String? screen) {
    if (screen != 'backup' || !mounted) return;
    final s = ref.read(settingsProvider);
    if (!s.setupDone || ref.read(connectionProvider).sessionEnded) return;
    final nav = _navigator.currentState;
    if (nav == null) return;
    nav.popUntil((r) => r.isFirst);
    openBackup(nav.context);
  }

  @override
  Widget build(BuildContext context) {
    final setupDone = ref.watch(settingsProvider.select((s) => s.setupDone));
    final ended = setupDone && ref.watch(connectionProvider.select((c) => c.sessionEnded));
    // Keeps the library copy up to date while signed in (the real one only).
    if (setupDone && !ended && ref.watch(liveLibraryProvider)) ref.watch(libraryKeeperProvider);
    return MaterialApp(
      navigatorKey: _navigator,
      title: 'Phlox',
      debugShowCheckedModeBanner: false,
      theme: PhloxTheme.light(),
      darkTheme: PhloxTheme.dark(),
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
