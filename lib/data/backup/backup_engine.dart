import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';

import '../db/phone_db.dart';
import '../models.dart';
import '../repositories.dart';
import '../settings/settings.dart';

enum Network { wifi, mobile, none }

/// Why a pass stops early.
enum _Stop { server, signedOut }

/// A file uploading now and how far along it is.
class UploadingNow {
  const UploadingNow(this.asset, this.progress);
  final PhoneAsset asset;
  final double progress;
}

/// SHA-1 of a file as hex, worked out off the main thread so the screens
/// stay smooth.
Future<String> sha1OfFile(String path) => Isolate.run(() async => (await sha1.bind(File(path).openRead()).first).toString());

/// The backup, one pass at a time: find photos in the chosen folders,
/// fingerprint them, ask the server which it already has, send the rest.
/// The same code runs in the background (lib/background.dart).
class BackupEngine {
  BackupEngine({
    required this.db,
    required this.media,
    required this.server,
    required this.settings,
    required this.updateSettings,
    required this.findServer,
    required this.network,
    this.charging,
    this.hash = sha1OfFile,
  });

  /// Whether the phone is charging; null when Android already checked
  /// (the background worker only starts while charging, if asked).
  final Future<bool> Function()? charging;

  final PhoneDb db;
  final PhoneMedia media;
  final UploadServer server;
  final AppSettings Function() settings;
  final void Function(AppSettings Function(AppSettings s) change) updateSettings;

  /// The server address that answers right now, or null.
  final Future<String?> Function() findServer;
  final Future<Network> Function() network;
  final Future<String> Function(String path) hash;

  /// Automatic tries per file before it waits for retry.
  static const maxTries = 3;

  /// The first file still going up, with the progress of all those going
  /// up together (0 to 1); null when none is.
  final uploading = ValueNotifier<UploadingNow?>(null);

  /// Every file going up now: up to [photosAtOnce] photos, or one video.
  final sending = ValueNotifier<List<UploadingNow>>(const []);

  /// Photos are small: a few at once fill the wait between them. Videos are
  /// big and go alone.
  static const photosAtOnce = 3;

  final _sending = <String, UploadingNow>{};

  void _showSending() {
    final now = _sending.values.toList();
    sending.value = now;
    uploading.value = now.isEmpty ? null : UploadingNow(now.first.asset, now.map((u) => u.progress).reduce((a, b) => a + b) / now.length);
  }

  /// Why the last pass stopped early, or null.
  final waitingFor = ValueNotifier<String?>(null);

  /// Called when the session ended on the server.
  VoidCallback? onSignedOut;

  /// A short line per pass for the phone's log (no names or keys).
  void Function(String line)? log;

  var _busy = false;
  var _again = false;

  /// Photos asked for from the viewer ("back up now"): sent ahead of the rest.
  final first = <String>{};

  Future<List<PhoneAsset>> _takeFirst(bool videos) async {
    final out = <PhoneAsset>[];
    for (final id in first.toList()) {
      first.remove(id);
      var a = await db.byId(id);
      if (a == null || a.state != BackupState.waiting || (a.isVideo && !videos)) continue;
      if (a.checksum == null) {
        final path = await media.pathOf(id);
        if (path == null) continue;
        try {
          await db.setChecksum(id, await hash(path), sizeBytes: await _length(path));
        } on Object {
          continue;
        }
        a = await db.byId(id);
        if (a == null) continue;
      }
      out.add(a);
    }
    return out;
  }

  /// Phlox was left mid-backup: finish the file being sent, then stop, so
  /// Android's background worker can carry on (it waits for the lock).
  var handingOff = false;

  bool get _stopping => handingOff || settings().backupPaused;

  bool get busy => _busy;

  /// Runs a pass. If one is running, another follows it.
  Future<void> run() async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      do {
        _again = false;
        final before = await db.watchCounts().first;
        await _pass();
        final after = await db.watchCounts().first;
        log?.call('pass: ${after.done} of ${after.total} backed up, sent ${after.done - before.done}${waitingFor.value == null ? '' : ', waiting for ${waitingFor.value}'}');
      } while (_again && !_stopping);
    } on Object catch (e) {
      log?.call('pass failed: ${e.runtimeType}');
      rethrow;
    } finally {
      _busy = false;
      _sending.clear();
      _showSending();
    }
  }

  /// Scans one at a time: a rescan and a pass's own scan don't overlap.
  Future<void> _scanning = Future.value();

  /// Reads the phone's folders again now, without waiting for a pass: the
  /// waiting count follows a folder (or videos) being switched on or off
  /// right away. Only the phone is read, never the network.
  Future<void> rescan() => _scan();

  /// Looks only for photos made since the newest one known, so a new photo
  /// shows as soon as Phlox opens; [rescan] reads everything after.
  Future<void> quickScan() {
    final next = _scanning.then((_) => _quickScanOnce(), onError: (Object _) => _quickScanOnce());
    _scanning = next.catchError((Object _) {});
    return next;
  }

  Future<void> _quickScanOnce() async {
    if (await media.photoAccess() == MediaAccess.no) return;
    final newest = await db.newestPhone();
    // Nothing known yet: the full scan does it all.
    if (newest == null) return;
    final s = settings();
    final cutoff = s.backupExisting ? null : s.backupFrom;
    final since = newest.subtract(const Duration(minutes: 1));
    final clock = Stopwatch()..start();
    var found = 0;
    for (final f in await media.folders()) {
      if (!s.backsUp(f)) continue;
      final rows = _rows(await media.filesSince(f.id, since), s, cutoff);
      found += rows.length;
      await db.addNew(rows);
    }
    log?.call('quick look: $found recent in ${clock.elapsedMilliseconds} ms');
  }

  List<PhoneAssetsCompanion> _rows(List<PhoneFile> files, AppSettings s, DateTime? cutoff) => [
        for (final x in files.where((x) => s.backupVideos || !x.isVideo))
          PhoneAssetsCompanion.insert(
            id: x.id,
            folderId: x.folderId,
            name: x.name,
            createdAt: x.createdAt,
            modifiedAt: x.modifiedAt,
            isVideo: Value(x.isVideo),
            durationMs: Value(x.durationMs),
            state: cutoff != null && x.createdAt.isBefore(cutoff) ? BackupState.skipped : BackupState.waiting,
          ),
      ];

  Future<void> _scan() {
    final next = _scanning.then((_) => _scanOnce(), onError: (Object _) => _scanOnce());
    _scanning = next.catchError((Object _) {});
    return next;
  }

  Future<void> _scanOnce() async {
    if (await media.photoAccess() == MediaAccess.no) return;
    final s = settings();
    final folders = await media.folders();
    final chosen = [for (final f in folders) if (s.backsUp(f)) f];
    await db.dropFolders({for (final f in chosen) f.id});

    DateTime? cutoff;
    if (!s.backupExisting) {
      cutoff = s.backupFrom;
      if (cutoff == null) {
        cutoff = DateTime.now();
        updateSettings((s) => s.copyWith(backupFrom: cutoff));
      }
    }
    if (!s.backupVideos) await db.dropVideos();
    for (final f in chosen) {
      final files = await media.files(f.id);
      await db.dropMissing(f.id, {for (final x in files) x.id});
      await db.addNew(_rows(files, s, cutoff));
    }
    await db.applyCutoff(cutoff);
  }

  Future<void> _pass() async {
    if (await media.photoAccess() == MediaAccess.no) {
      waitingFor.value = 'photo access';
      return;
    }
    await _scan();
    final s = settings();
    if (s.backupPaused) return;
    // Nothing new: stop here, without touching the network or the Pi. Most
    // safety checks end like this.
    if (!await db.hasWork(maxTries: maxTries)) {
      waitingFor.value = null;
      return;
    }

    final net = await network();
    if (net == Network.none) {
      waitingFor.value = 'a connection';
      return;
    }
    if (s.wifiOnly && net != Network.wifi) {
      waitingFor.value = 'wi-fi';
      return;
    }
    if (s.chargingOnly && charging != null && !await charging!()) {
      waitingFor.value = 'charging';
      return;
    }
    final videos = net == Network.wifi || s.videosOnMobileData;
    final address = await findServer();
    if (address == null) {
      waitingFor.value = 'the server';
      return;
    }
    waitingFor.value = null;

    while (!_stopping) {
      final asked = await _takeFirst(videos);
      // Fingerprint a few, then send what's ready.
      final unhashed = await db.needingChecksum(20, maxTries: maxTries, smallFirst: settings().smallFirst);
      for (final a in unhashed) {
        if (_stopping) return;
        final path = await media.pathOf(a.id);
        if (path == null) {
          await db.mark(a.id, BackupState.failed, error: "the file isn't on the phone any more", giveUp: true);
          continue;
        }
        try {
          final checksum = await hash(path);
          await db.setChecksum(a.id, checksum, sizeBytes: await _length(path));
        } on Object {
          await db.mark(a.id, BackupState.failed, error: "couldn't read the file", tried: true);
        }
      }
      final next = await db.toSend(settings().smallFirst ? 10 : 50, maxTries: maxTries, videos: videos, smallFirst: settings().smallFirst);
      final batch = [...asked, for (final a in next) if (!asked.any((x) => x.id == a.id)) a];
      if (batch.isEmpty) {
        if (unhashed.isEmpty) break;
        continue;
      }

      final Map<String, (Verdict, String?)>? verdicts;
      try {
        verdicts = await server.whichToSend(address, {for (final a in batch) a.id: a.checksum!});
      } on Object {
        waitingFor.value = 'the server';
        return;
      }
      if (verdicts == null) return _signedOut();

      // Photos go up a few at once, videos alone. A problem with the
      // connection or the server (or a stop) starts no new file; the ones
      // already going finish.
      final going = <Future<void>>{};
      _Stop? stop;
      Future<void> waitFor(int atMost) async {
        while (going.length > atMost) {
          await Future.any(going);
        }
      }

      files:
      for (final a in batch) {
        // A photo asked for meanwhile ("back up now"): let the files going
        // up finish, then start a new batch with it first.
        if (_stopping || stop != null || first.isNotEmpty) break;
        // Its folder was unticked (or videos switched off) mid-batch.
        if (await db.byId(a.id) == null) continue;
        final (verdict, remoteId) = verdicts[a.id] ?? (Verdict.send, null);
        switch (verdict) {
          case Verdict.have:
            await db.mark(a.id, BackupState.onServer, remoteId: remoteId);
          case Verdict.cannot:
            await db.mark(a.id, BackupState.failed, error: "immich can't take this kind of file", giveUp: true);
          case Verdict.send:
            final path = await media.pathOf(a.id);
            if (path == null) {
              await db.mark(a.id, BackupState.failed, error: "the file isn't on the phone any more", giveUp: true);
              continue;
            }
            // A video waits for the photos going up, and nothing joins it.
            await waitFor(a.isVideo ? 0 : photosAtOnce - 1);
            if (_stopping || stop != null || first.isNotEmpty) break files;
            late final Future<void> one;
            one = _send(address, a, path).then((s) => stop ??= s).whenComplete(() => going.remove(one));
            going.add(one);
            if (a.isVideo) await waitFor(0);
        }
      }
      await waitFor(0);
      switch (stop) {
        case _Stop.server:
          waitingFor.value = 'the server';
          return;
        case _Stop.signedOut:
          return _signedOut();
        case null:
          if (_stopping) return;
      }
    }
  }

  /// Sends one file and records how it went; why to stop, if it should.
  /// Never throws: it runs alongside others, where nothing waits on it.
  Future<_Stop?> _send(String address, PhoneAsset a, String path) async {
    try {
      return await _sendOne(address, a, path);
    } on Object catch (e) {
      log?.call('sending ${a.name} failed: $e');
      try {
        await db.mark(a.id, BackupState.failed, error: "couldn't send it", tried: true);
      } on Object {
        // The database itself is the trouble; the next pass tries again.
      }
      return _Stop.server;
    }
  }

  Future<_Stop?> _sendOne(String address, PhoneAsset a, String path) async {
    _sending[a.id] = UploadingNow(a, 0);
    _showSending();
    final UploadResult result;
    try {
      result = await server.upload(
        address,
        UploadItem(id: a.id, path: path, name: a.name, createdAt: a.createdAt, modifiedAt: a.modifiedAt, checksum: a.checksum!, isVideo: a.isVideo, durationMs: a.durationMs),
        (p) {
          if (!_sending.containsKey(a.id)) return;
          _sending[a.id] = UploadingNow(a, p);
          _showSending();
        },
      );
    } finally {
      _sending.remove(a.id);
      _showSending();
    }
    switch (result) {
      case Sent(:final remoteId, :final duplicate):
        await db.mark(a.id, duplicate ? BackupState.onServer : BackupState.uploaded, remoteId: remoteId);
        return null;
      case NotSent(:final reason, :final giveUp):
        await db.mark(a.id, BackupState.failed, error: reason, tried: true, giveUp: giveUp);
        // The connection or server is the problem: stop this pass instead
        // of failing every file in turn.
        return giveUp ? null : _Stop.server;
      case SignedOut():
        return _Stop.signedOut;
    }
  }

  /// The file's size, for the backup screen; null if it can't be read.
  static Future<int?> _length(String path) async {
    try {
      return await File(path).length();
    } on FileSystemException {
      return null;
    }
  }

  void _signedOut() {
    waitingFor.value = 'sign in';
    onSignedOut?.call();
  }
}
