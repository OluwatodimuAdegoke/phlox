import 'package:flutter/material.dart';

import 'core/theme/thread_theme.dart';
import 'features/shell/app_shell.dart';

class ThreadApp extends StatelessWidget {
  const ThreadApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Thread',
      debugShowCheckedModeBanner: false,
      theme: ThreadTheme.light(),
      darkTheme: ThreadTheme.dark(),
      themeMode: ThemeMode.system, // follows the phone
      home: const AppShell(),
    );
  }
}
