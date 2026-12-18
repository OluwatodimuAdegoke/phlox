import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/settings/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Draw behind the status and navigation bars (Android's edge-to-edge).
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Settings live on the phone; read them once before the first frame.
  final prefs = await SharedPreferences.getInstance();
  runApp(ProviderScope(
    overrides: [storeProvider.overrideWithValue(PrefsStore(prefs))],
    child: const ThreadApp(),
  ));
}
