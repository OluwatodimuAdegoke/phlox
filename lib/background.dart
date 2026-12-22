import 'dart:ui';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/backup/backup_engine.dart';
import 'data/backup/live_backup.dart';
import 'data/backup/problem_note.dart';
import 'data/connection.dart';
import 'data/db/phone_db.dart';
import 'data/immich/immich_server.dart';
import 'data/immich/net_rules.dart';
import 'data/immich/session_store.dart';
import 'data/phone/device_phone_media.dart';
import 'data/providers.dart';
import 'data/settings/settings.dart';

/// The backup with Phlox closed. Android's BackupWorker starts a hidden
/// Flutter engine that runs this, the same engine code as the screens use,
/// then tells it when it's done.
@pragma('vm:entry-point')
Future<void> backgroundBackup() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  const channel = MethodChannel('phlox/background');
  var ok = true;
  PhoneDb? db;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload(); // the screens may have just changed something
    late final ProviderContainer container;
    // The same rules as the screens: a locked address only on its Wi-Fi
    // (if Android says which Wi-Fi in the background), and so on.
    final guard = NetGuard(addresses: () => container.read(settingsProvider).addresses, wifi: const AndroidWifi(), links: androidLinks);
    final server = ImmichServer(sessions: SecureSessionStore(), client: guard.client(), allowed: guard.check);
    container = ProviderContainer(overrides: [
      storeProvider.overrideWithValue(PrefsStore(prefs)),
      netGuardProvider.overrideWithValue(guard),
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
        ..log = (line) => print('PhloxBackup background $line');
      String? sendingNow() {
        final now = engine.sending.value;
        return now.isEmpty ? null : now.length == 1 ? now.first.asset.name : '${now.first.asset.name} + ${now.length - 1} more';
      }

      Future<void> tell() => db!.watchCounts().first.then((c) => channel.invokeMethod('progress', {'done': c.done, 'total': c.total, 'name': sendingNow()}));
      // A file started or finished (progress within a file isn't shown here).
      var shown = '';
      engine.sending.addListener(() {
        final ids = engine.sending.value.map((u) => u.asset.id).join(',');
        if (ids == shown) return;
        shown = ids;
        tell();
      });
      final before = await db.watchCounts().first;
      await engine.run();
      await tell();
      final after = await db.watchCounts().first;
      final line = problemNote(
        waitingFor: engine.waitingFor.value,
        newFailures: (after.failed - before.failed).clamp(0, 1 << 30),
        lastDone: after.lastDone,
        waiting: after.total - after.done,
        now: DateTime.now(),
      );
      // Each problem is told once; it's forgotten when it clears.
      await prefs.reload();
      final last = prefs.getString('lastProblem');
      if (line == null) {
        await prefs.remove('lastProblem');
      } else if (line != last && container.read(settingsProvider).problemNotes) {
        await prefs.setString('lastProblem', line);
        await channel.invokeMethod('problem', {'text': line});
      }
    }
    container.dispose();
  } on Object catch (e, stack) {
    ok = false;
    // Shows in the phone's log. Errors here never carry the login.
    // ignore: avoid_print
    print('PhloxBackup dart: ${e.runtimeType}: $e\n${stack.toString().split('\n').take(6).join('\n')}');
  } finally {
    await db?.close();
  }
  await channel.invokeMethod('finished', {'ok': ok});
}
