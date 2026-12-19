import 'dart:ui';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/backup/backup_engine.dart';
import 'data/backup/live_backup.dart';
import 'data/connection.dart';
import 'data/db/phone_db.dart';
import 'data/immich/immich_server.dart';
import 'data/immich/session_store.dart';
import 'data/phone/device_phone_media.dart';
import 'data/providers.dart';
import 'data/settings/settings.dart';

/// The backup with Thread closed. Android's BackupWorker starts a hidden
/// Flutter engine that runs this, the same engine code as the screens use,
/// then tells it when it's done.
@pragma('vm:entry-point')
Future<void> backgroundBackup() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  const channel = MethodChannel('thread/background');
  var ok = true;
  PhoneDb? db;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload(); // the screens may have just changed something
    final server = ImmichServer(sessions: SecureSessionStore());
    final container = ProviderContainer(overrides: [
      storeProvider.overrideWithValue(PrefsStore(prefs)),
      serverSourceProvider.overrideWithValue(server),
    ]);
    final s = container.read(settingsProvider);
    if (s.setupDone && !s.backupPaused) {
      db = PhoneDb.open();
      final engine = BackupEngine(
        db: db,
        media: await DevicePhoneMedia.forBackground(),
        server: server,
        settings: () => container.read(settingsProvider),
        // Read fresh first, so a change made on the screens meanwhile isn't
        // written over with this run's older copy.
        updateSettings: (change) => prefs.reload().then((_) {
          container.invalidate(settingsProvider);
          container.read(settingsProvider.notifier).update(change);
        }),
        findServer: () async => (await container.read(connectionProvider.notifier).look()).address,
        network: () async => networkFrom(await Connectivity().checkConnectivity()),
      )
        // ignore: avoid_print
        ..log = (line) => print('ThreadBackup background $line');
      Future<void> tell() => db!.watchCounts().first.then((c) => channel.invokeMethod('progress', {'done': c.done, 'total': c.total, 'name': engine.uploading.value?.asset.name}));
      engine.uploading.addListener(() {
        // A new file started (progress within a file isn't shown here).
        if (engine.uploading.value?.progress == 0) tell();
      });
      await engine.run();
      await tell();
    }
    container.dispose();
  } on Object catch (e, stack) {
    ok = false;
    // Shows in the phone's log. Errors here never carry the login.
    // ignore: avoid_print
    print('ThreadBackup dart: ${e.runtimeType}: $e\n${stack.toString().split('\n').take(6).join('\n')}');
  } finally {
    await db?.close();
  }
  await channel.invokeMethod('finished', {'ok': ok});
}
