import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/connection.dart';
import 'data/immich/immich_server.dart';
import 'data/immich/session_store.dart';
import 'data/phone/device_phone_media.dart';
import 'data/providers.dart';
import 'data/settings/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Draw behind the status and navigation bars (Android's edge-to-edge).
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Settings live on the phone; read them once before the first frame.
  final prefs = await SharedPreferences.getInstance();
  runApp(ProviderScope(
    overrides: [
      storeProvider.overrideWithValue(PrefsStore(prefs)),
      // The real server, with the login session in Android's secure storage.
      // Photos, backup progress and the graph are still sample data.
      serverSourceProvider.overrideWithValue(ImmichServer(sessions: SecureSessionStore())),
      networkChangesProvider.overrideWithValue(Connectivity().onConnectivityChanged.map((_) {})),
      // The phone's real permissions and folders.
      phoneMediaProvider.overrideWithValue(DevicePhoneMedia()),
    ],
    child: const ThreadApp(),
  ));
}
