import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
// The background backup's entry point: imported so it's built into the app.
// ignore: unused_import
import 'background.dart';
import 'data/backup/background_schedule.dart';
import 'data/backup/live_backup.dart';
import 'data/connection.dart';
import 'data/db/phone_db.dart';
import 'data/immich/immich_server.dart';
import 'data/immich/net_rules.dart';
import 'data/immich/session_store.dart';
import 'data/library/helper_graph.dart';
import 'data/library/images.dart';
import 'data/library/live_library.dart';
import 'data/library/video_proxy.dart';
import 'data/phone/device_phone_media.dart';
import 'data/providers.dart';
import 'data/settings/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Draw behind the status and navigation bars (Android's edge-to-edge).
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Bundled fonts: Tabler's icons (MIT) and Geist (SIL Open Font License).
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Tabler Icons'], await rootBundle.loadString('assets/fonts/TablerIcons-LICENSE.txt'));
    yield LicenseEntryWithLineBreaks(['Geist', 'Geist Mono'], await rootBundle.loadString('assets/fonts/Geist-LICENSE.txt'));
  });
  // Settings live on the phone; read them once before the first frame.
  final prefs = await SharedPreferences.getInstance();
  final sessions = SecureSessionStore();
  late final ProviderContainer container;
  // Every connection to the server and the helper goes through these rules.
  final guard = NetGuard(addresses: () => container.read(settingsProvider).addresses, wifi: const AndroidWifi(), links: androidLinks);
  final client = guard.client();
  final server = ImmichServer(sessions: sessions, client: client, allowed: guard.check);
  final db = PhoneDb.open();
  final media = DevicePhoneMedia();
  // Pictures come from whichever address works now (home or away).
  final pictures = PictureCache(
    server: server,
    findServer: () => container.read(connectionProvider.notifier).address(),
    dir: () async => Directory(
      '${(await getApplicationCacheDirectory()).path}/pictures',
    ).create(recursive: true),
  );
  container = ProviderContainer(
    overrides: [
      storeProvider.overrideWithValue(PrefsStore(prefs)),
      netGuardProvider.overrideWithValue(guard),
      // The real server, with the login session in Android's secure storage.
      serverSourceProvider.overrideWithValue(server),
      uploadServerProvider.overrideWithValue(server),
      serverSpaceProvider.overrideWith((ref) async {
        final at = await container.read(connectionProvider.notifier).address();
        return at == null ? null : server.space(at);
      }),
      serverTrashDaysProvider.overrideWith((ref) async {
        final at = await container.read(connectionProvider.notifier).address();
        return at == null ? null : server.trashDays(at);
      }),
      // The real backup, with its record of phone photos.
      phoneDbProvider.overrideWithValue(db),
      backupStatusProvider.overrideWith(LiveBackupNotifier.new),
      // Android wakes the backup with Phlox closed.
      backgroundScheduleProvider.overrideWithValue(AndroidSchedule()),
      networkChangesProvider.overrideWithValue(
        Connectivity().onConnectivityChanged.map((_) {}),
      ),
      // The phone's real permissions and folders.
      phoneMediaProvider.overrideWithValue(media),
      // The real library: the server's copied to the phone, plus the
      // phone's photos not backed up yet. The graph from the helper on the
      // Pi (phlox-helper).
      ...liveLibraryOverrides(
        db: db,
        server: server,
        pictures: pictures,
        media: media,
        videos: VideoProxy(client),
        graph: (address, port) => HelperGraph(
          sessions: sessions,
          address: address,
          port: port,
          client: client,
          allowed: guard.check,
          cacheFile: () async => File('${(await getApplicationSupportDirectory()).path}/graph.json'),
        ),
      ),
    ],
  );
  // The background backup may have saved a setting while Phlox was
  // away: read them again on return, before anything writes over them.
  AppLifecycleListener(onResume: () async {
    await prefs.reload();
    container.invalidate(settingsProvider);
    // Back from Android's settings (location turned on, say), or after a
    // while away: an address that wasn't allowed may be now.
    if (container.read(settingsProvider).setupDone && !container.read(connectionProvider).connected) {
      unawaited(container.read(connectionProvider.notifier).look());
    }
  });
  // Copies made for sharing (a video can be big): the apps they went to
  // have read them by now.
  unawaited(getTemporaryDirectory().then((t) => Directory('${t.path}/share').delete(recursive: true)).catchError((Object _) => Directory('')));
  runApp(
    UncontrolledProviderScope(container: container, child: const PhloxApp()),
  );
}
