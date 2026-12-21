import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../connection.dart';
import '../db/phone_db.dart';
import '../models.dart';
import '../providers.dart';
import '../repositories.dart';
import '../settings/settings.dart';
import 'background_schedule.dart';
import 'backup_engine.dart';

/// The phone database, opened once in main.dart.
final phoneDbProvider = Provider<PhoneDb>((ref) => throw UnimplementedError('opened in main.dart'));

/// Where uploads go, set in main.dart.
final uploadServerProvider = Provider<UploadServer>((ref) => throw UnimplementedError('set in main.dart'));

Network networkFrom(List<ConnectivityResult> r) => r.contains(ConnectivityResult.wifi) || r.contains(ConnectivityResult.ethernet)
    ? Network.wifi
    : r.contains(ConnectivityResult.mobile)
        ? Network.mobile
        : Network.none;

/// The real backup, while Phlox is open: runs the engine when it opens,
/// when the network or the server comes back, when backup settings
/// change, and every 10 minutes. With Phlox closed, BackupWorker runs it.
class LiveBackupNotifier extends BackupNotifier {
  late BackupEngine _engine;
  var _counts = const BackupCounts();
  var _net = 'wi-fi';
  var _failReason = '';
  /// Thumbnails of the files going up, by phone id.
  final _thumbs = <String, Photo>{};
  String? _firstFor;
  double _shownProgress = 0;

  @override
  BackupStatus build() {
    final db = ref.watch(phoneDbProvider);
    final media = ref.read(phoneMediaProvider);
    final schedule = ref.read(backgroundScheduleProvider);
    _engine = BackupEngine(
      db: db,
      media: media,
      server: ref.read(uploadServerProvider),
      settings: () => ref.read(settingsProvider),
      updateSettings: (change) => ref.read(settingsProvider.notifier).update(change),
      findServer: () => ref.read(connectionProvider.notifier).address(),
      network: () async {
        final n = networkFrom(await Connectivity().checkConnectivity());
        _net = switch (n) { Network.wifi => 'wi-fi', Network.mobile => 'mobile data', Network.none => 'no connection' };
        return n;
      },
      charging: schedule.charging,
    )
      ..onSignedOut = (() => ref.read(connectionProvider.notifier).look())
      // ignore: avoid_print
      ..log = (line) => print('PhloxBackup app $line');

    final counts = db.watchCounts().listen((c) async {
      _counts = c;
      _failReason = c.failed > 0 ? (await db.lastError() ?? '') : '';
      if (ref.mounted) _emit();
    });
    void onUploading() {
      final now = _engine.uploading.value;
      if (now == null) {
        _emit();
        return;
      }
      if (now.asset.id != _firstFor) {
        _firstFor = now.asset.id;
        _shownProgress = now.progress;
        _emit();
      } else if ((now.progress - _shownProgress).abs() >= 0.01 || now.progress == 1) {
        // Redraw on whole percents, not on every chunk sent.
        _shownProgress = now.progress;
        _emit();
      }
    }

    // A background run finished (MainActivity.kt): read the phone's
    // database again, since its writes don't reach these screens by
    // themselves. Counts, the grid and the library sync follow.
    const events = MethodChannel('phlox/events');
    events.setMethodCallHandler((call) async {
      if (call.method == 'backgroundDone' && ref.mounted) {
        final db = ref.read(phoneDbProvider);
        db.markTablesUpdated(db.allTables);
      }
    });

    _engine.uploading.addListener(onUploading);
    // Which files are going up (not their progress, which comes above).
    var sendingIds = '';
    var shownPercents = '';
    final loading = <String>{};
    void onSending() {
      final going = _engine.sending.value;
      final ids = going.map((u) => u.asset.id).join(',');
      if (ids == sendingIds) {
        // Redraw on whole percents, not on every chunk sent.
        final percents = going.map((u) => (u.progress * 100).floor()).join(',');
        if (percents != shownPercents) {
          shownPercents = percents;
          _emit();
        }
        return;
      }
      sendingIds = ids;
      _thumbs.removeWhere((id, _) => !going.any((u) => u.asset.id == id));
      for (final u in going) {
        final a = u.asset;
        if (_thumbs.containsKey(a.id) || !loading.add(a.id)) continue;
        media.thumbnail(a.id).then((bytes) {
          loading.remove(a.id);
          if (bytes == null || !ref.mounted || !_engine.sending.value.any((x) => x.asset.id == a.id)) return;
          _thumbs[a.id] = Photo(id: a.id, image: MemoryImage(bytes), width: 1, height: 1, takenAt: a.createdAt, sizeBytes: a.sizeBytes);
          _emit();
        });
      }
      _emit();
    }

    _engine.sending.addListener(onSending);
    _engine.waitingFor.addListener(_emit);
    // Android tells of a new network before it's fully switched over (still
    // "not on wi-fi" right then), so look again once it has settled.
    Timer? settle;
    final networkChanges = ref.read(networkChangesProvider).listen((_) {
      _kick();
      settle?.cancel();
      settle = Timer(const Duration(seconds: 5), _kick);
    });
    final every = Timer.periodic(const Duration(minutes: 10), (_) => _kick());
    final life = AppLifecycleListener(
      onResume: () {
        _engine.handingOff = false;
        _freshen();
      },
      onHide: _handOff,
    );
    ref.listen(connectionProvider.select((c) => c.connected), (_, now) {
      if (now) _kick();
      _emit();
    });
    // Signed in again: drop "waiting for sign in" and carry on now, not at
    // the next wake-up (a run that lost the login mid-way stopped there).
    ref.listen(connectionProvider.select((c) => c.signIns), (_, _) {
      if (_engine.waitingFor.value == 'sign in') _engine.waitingFor.value = null;
      _kick();
    });
    ref.listen(settingsProvider.select((s) => (s.foldersOn, s.wifiOnly, s.videosOnMobileData, s.backupVideos, s.backupExisting, s.backupPaused, s.chargingOnly)), (_, _) => _kick());
    // Folders ticked or unticked: the counts follow now, even mid-upload.
    ref.listen(settingsProvider.select((s) => (s.foldersOn, s.backupExisting, s.backupVideos)), (_, _) => unawaited(_engine.rescan().catchError((Object _) {})));
    // Keep Android's wake-ups in step with the settings.
    void reschedule() => schedule.apply(ref.read(settingsProvider));
    ref.listen(settingsProvider.select((s) => (s.setupDone, s.backupPaused, s.wifiOnly, s.chargingOnly, s.checkEveryMinutes)), (_, _) => reschedule());
    reschedule();
    ref.onDispose(() {
      events.setMethodCallHandler(null);
      counts.cancel();
      networkChanges.cancel();
      settle?.cancel();
      every.cancel();
      life.dispose();
      _engine.uploading.removeListener(onUploading);
      _engine.sending.removeListener(onSending);
      _engine.waitingFor.removeListener(_emit);
    });

    Future.microtask(_freshen);
    return _status();
  }

  late final _turns = BackupTurns(
    claim: () => ref.read(backgroundScheduleProvider).claim(),
    release: () => ref.read(backgroundScheduleProvider).release(),
    run: () async {
      if (ref.mounted) await _engine.run();
    },
    skipped: () {
      // ignore: avoid_print
      print('PhloxBackup app: background run going, skipped');
    },
  );

  void _kick() {
    if (ref.mounted) unawaited(_turns.kick());
  }

  /// Phlox opened: new photos show at once (a quick look that only reads
  /// the phone, even while a background run has the backup), then a pass.
  void _freshen() {
    if (!ref.mounted) return;
    unawaited(_engine.quickScan().catchError((Object e) {
      // ignore: avoid_print
      print('PhloxBackup app quick look failed: $e');
    }).whenComplete(_kick));
  }

  /// Phlox left with files still waiting: this side stops after the file
  /// it's sending, and Android's background worker starts now and carries
  /// on (with its notification), instead of at its next check.
  void _handOff() {
    if (!ref.mounted) return;
    final s = ref.read(settingsProvider);
    if (!s.setupDone || s.backupPaused || _counts.nextPhotos + _counts.nextVideos == 0) return;
    _engine.handingOff = true;
    unawaited(ref.read(backgroundScheduleProvider).handOff().catchError((Object _) {}));
  }

  void _emit() {
    if (ref.mounted) state = _status();
  }

  BackupStatus _status() {
    final c = _counts;
    final conn = ref.read(connectionProvider);
    final now = _engine.uploading.value;
    final home = conn.place != Place.away;
    return BackupStatus(
      done: c.done,
      total: c.total,
      network: _net,
      running: !ref.read(settingsProvider).backupPaused,
      place: home ? 'home' : 'away',
      route: home ? 'home address' : 'away address',
      uploading: now == null ? null : _thumbs[now.asset.id],
      uploadingFiles: [
        for (final u in _engine.sending.value) UploadingFile(id: u.asset.id, name: u.asset.name, progress: u.progress, photo: _thumbs[u.asset.id], sizeBytes: u.asset.sizeBytes),
      ],
      uploadingName: now?.asset.name,
      uploadingIds: {for (final u in _engine.sending.value) u.asset.id},
      uploadProgress: now?.progress ?? 0,
      nextPhotos: c.nextPhotos,
      nextVideos: c.nextVideos,
      failed: c.failed,
      failReason: _failReason,
      doneToday: c.doneToday,
      onServer: c.done,
      phoneOnly: c.total - c.done,
      lastFinished: c.lastDone,
      waitingFor: _engine.waitingFor.value,
    );
  }

  @override
  void pause() => ref.read(settingsProvider.notifier).update((s) => s.copyWith(backupPaused: true));

  @override
  void resume() => ref.read(settingsProvider.notifier).update((s) => s.copyWith(backupPaused: false));

  @override
  void retry() => ref.read(phoneDbProvider).retryFailed().then((_) => _kick());

  @override
  void backUpNow(String phoneId) {
    ref.read(phoneDbProvider).retryOne(phoneId).then((waiting) {
      if (!waiting) return;
      _engine.first.add(phoneId);
      _kick();
    });
  }
}
