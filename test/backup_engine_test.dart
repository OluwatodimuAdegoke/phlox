import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phlox/data/backup/backup_engine.dart';
import 'package:phlox/data/db/phone_db.dart';
import 'package:phlox/data/models.dart';
import 'package:phlox/data/repositories.dart';
import 'package:phlox/data/sample/sample_library.dart';
import 'package:phlox/data/settings/settings.dart';

/// A phone with a camera folder and a screenshots folder.
class FakePhone extends SampleMedia {
  FakePhone() {
    photos = MediaAccess.all;
  }

  final camera = <PhoneFile>[
    for (var i = 0; i < 5; i++) PhoneFile(id: 'c$i', folderId: 'cam', name: 'IMG_$i.jpg', createdAt: DateTime(2026, 12, 10 + i), modifiedAt: DateTime(2026, 12, 10 + i)),
    PhoneFile(id: 'v0', folderId: 'cam', name: 'VID_0.mp4', createdAt: DateTime(2026, 12, 16), modifiedAt: DateTime(2026, 12, 16), isVideo: true, durationMs: 4000),
  ];
  final shots = [PhoneFile(id: 's0', folderId: 'shots', name: 'Screenshot_0.png', createdAt: DateTime(2026, 12, 1), modifiedAt: DateTime(2026, 12, 1))];

  @override
  Future<List<BackupFolder>> folders({bool places = false}) async => [
        BackupFolder(id: 'cam', name: 'camera', count: camera.length, camera: true),
        BackupFolder(id: 'shots', name: 'screenshots', count: shots.length),
      ];

  @override
  Future<List<PhoneFile>> files(String folderId) async => folderId == 'cam' ? camera : shots;

  /// Gone from the phone after the scan found them.
  final missing = <String>{};

  @override
  Future<String?> pathOf(String id) async => missing.contains(id) ? null : '/fake/$id';
}

/// A server that already has c0 and takes everything else.
class FakeServer implements UploadServer {
  final sent = <String>[];
  final asked = <String>[];
  void Function()? onSent;
  var down = false;
  var signedOut = false;

  @override
  Future<Map<String, (Verdict, String?)>?> whichToSend(String address, Map<String, String> checksums) async {
    if (down) throw StateError('no answer');
    if (signedOut) return null;
    asked.addAll(checksums.keys);
    return {for (final e in checksums.entries) e.key: e.value == 'sum-c0' ? (Verdict.have, 'remote-c0') : (Verdict.send, null)};
  }

  @override
  Future<UploadResult> upload(String address, UploadItem item, void Function(double) progress) async {
    progress(0.5);
    progress(1);
    sent.add(item.id);
    onSent?.call();
    return Sent('remote-${item.id}');
  }
}

void main() {
  late PhoneDb db;
  late FakePhone phone;
  late FakeServer server;
  late AppSettings settings;
  var net = Network.wifi;

  BackupEngine engine() => BackupEngine(
        db: db,
        media: phone,
        server: server,
        settings: () => settings,
        updateSettings: (change) => settings = change(settings),
        findServer: () async => 'http://192.168.1.20:2283',
        network: () async => net,
        hash: (path) async => 'sum-${path.split('/').last}',
      );

  setUp(() {
    db = PhoneDb(NativeDatabase.memory());
    phone = FakePhone();
    server = FakeServer();
    settings = const AppSettings(setupDone: true);
    net = Network.wifi;
  });
  tearDown(() => db.close());

  Future<BackupCounts> counts() => db.watchCounts().first;

  test('backs up the camera, skipping what the server has', () async {
    await engine().run();
    expect(server.sent, unorderedEquals(['c1', 'c2', 'c3', 'c4', 'v0']));
    expect(server.sent, isNot(contains('s0')), reason: 'screenshots are off');
    final c = await counts();
    expect(c.done, 6);
    expect(c.total, 6);
    // c0 was only checked (the server had it): not an upload.
    expect(c.doneToday, 5);
    expect((await db.byId('c0'))!.state, BackupState.onServer);
    // Newest first.
    expect(server.sent.first, 'v0');

    // A second pass sends nothing again, and with nothing new it doesn't
    // even ask the server or check the network.
    server.sent.clear();
    server.asked.clear();
    var lookedForServer = false;
    await BackupEngine(
      db: db,
      media: phone,
      server: server,
      settings: () => settings,
      updateSettings: (change) => settings = change(settings),
      findServer: () async {
        lookedForServer = true;
        return 'http://192.168.1.20:2283';
      },
      network: () async => net,
      hash: (path) async => 'sum-${path.split('/').last}',
    ).run();
    expect(server.sent, isEmpty);
    expect(server.asked, isEmpty);
    expect(lookedForServer, isFalse);
  });

  test('a quick scan finds only new photos, without sending anything', () async {
    final e = engine();
    await e.rescan();
    expect(await db.byId('c4'), isNotNull);
    // A new photo, and an old one the quick look shouldn't need to see.
    phone.camera.add(PhoneFile(id: 'c9', folderId: 'cam', name: 'IMG_9.jpg', createdAt: DateTime(2026, 12, 20), modifiedAt: DateTime(2026, 12, 20)));
    phone.camera.add(PhoneFile(id: 'old', folderId: 'cam', name: 'IMG_old.jpg', createdAt: DateTime(2026, 11, 1), modifiedAt: DateTime(2026, 11, 1)));
    await e.quickScan();
    expect((await db.byId('c9'))!.state, BackupState.waiting);
    expect(await db.byId('old'), isNull, reason: 'older than the newest known: left for the full scan');
    expect(server.sent, isEmpty);
    // Nothing known yet: the quick look leaves it all to the full scan.
    final fresh = PhoneDb(NativeDatabase.memory());
    addTearDown(fresh.close);
    await BackupEngine(db: fresh, media: phone, server: server, settings: () => settings, updateSettings: (_) {}, findServer: () async => null, network: () async => net, hash: (p) async => p).quickScan();
    expect(await fresh.byId('c9'), isNull);
  });

  test('waits for wi-fi, and holds videos back on mobile data', () async {
    net = Network.mobile;
    final e = engine();
    await e.run();
    expect(server.sent, isEmpty);
    expect(e.waitingFor.value, 'wi-fi');

    settings = settings.copyWith(wifiOnly: false);
    await e.run();
    expect(server.sent, isNot(contains('v0')));
    expect(server.sent, hasLength(4));
    settings = settings.copyWith(videosOnMobileData: true);
    await e.run();
    expect(server.sent, contains('v0'));
  });

  test('photos already on the phone off: only new ones', () async {
    settings = settings.copyWith(backupExisting: false, backupFrom: DateTime(2026, 12, 13));
    await engine().run();
    expect(server.sent, unorderedEquals(['c3', 'c4', 'v0']));
    expect((await counts()).total, 3);
    // Turning it back on brings the older ones.
    settings = settings.copyWith(backupExisting: true);
    await engine().run();
    expect(server.sent, containsAll(['c1', 'c2']));
  });

  test('photos go up three at a time, videos alone', () async {
    // Six more photos, so the pool fills.
    for (var i = 5; i < 11; i++) {
      phone.camera.add(PhoneFile(id: 'c$i', folderId: 'cam', name: 'IMG_$i.jpg', createdAt: DateTime(2026, 11, i), modifiedAt: DateTime(2026, 11, i)));
    }
    final slow = _SlowServer();
    final e = BackupEngine(db: db, media: phone, server: slow, settings: () => settings, updateSettings: (c) => settings = c(settings), findServer: () async => 'x', network: () async => net, hash: (path) async => 'sum-${path.split('/').last}');
    final seen = <int>[];
    e.sending.addListener(() => seen.add(e.sending.value.length));
    await e.run();
    expect(slow.sent, hasLength(11), reason: 'everything but c0, which the server has');
    expect(slow.most, BackupEngine.photosAtOnce);
    expect(slow.withVideo, 1, reason: 'nothing goes up alongside a video');
    expect(seen.reduce((a, b) => a > b ? a : b), BackupEngine.photosAtOnce);
    expect(e.sending.value, isEmpty);
    expect(e.uploading.value, isNull);
  });

  test('a photo asked for mid-batch waits only for the files going up', () async {
    for (var i = 5; i < 11; i++) {
      phone.camera.add(PhoneFile(id: 'c$i', folderId: 'cam', name: 'IMG_$i.jpg', createdAt: DateTime(2026, 11, i), modifiedAt: DateTime(2026, 11, i)));
    }
    settings = settings.copyWith(backupVideos: false);
    final slow = _SlowServer();
    late BackupEngine e;
    // c5 is the oldest, so it would go last; it's asked for as the first
    // photo starts.
    slow.onStart = () {
      if (slow.started == 1) e.first.add('c5');
    };
    e = BackupEngine(db: db, media: phone, server: slow, settings: () => settings, updateSettings: (c) => settings = c(settings), findServer: () async => 'x', network: () async => net, hash: (path) async => 'sum-${path.split('/').last}');
    await e.run();
    expect(slow.order.indexOf('c5'), lessThan(BackupEngine.photosAtOnce + 1), reason: 'started right after the ones already going: ${slow.order}');
    expect(slow.sent.toSet(), hasLength(slow.sent.length), reason: 'nothing sent twice');
  });

  test('a stop lets the files going up finish and starts no more', () async {
    for (var i = 5; i < 11; i++) {
      phone.camera.add(PhoneFile(id: 'c$i', folderId: 'cam', name: 'IMG_$i.jpg', createdAt: DateTime(2026, 11, i), modifiedAt: DateTime(2026, 11, i)));
    }
    settings = settings.copyWith(backupVideos: false);
    final slow = _SlowServer();
    late BackupEngine e;
    slow.onStart = () {
      // Paused as the second photo starts.
      if (slow.started == 2) settings = settings.copyWith(backupPaused: true);
    };
    e = BackupEngine(db: db, media: phone, server: slow, settings: () => settings, updateSettings: (c) => settings = c(settings), findServer: () async => 'x', network: () async => net, hash: (path) async => 'sum-${path.split('/').last}');
    await e.run();
    expect(slow.started, 2);
    expect(slow.sent, hasLength(2), reason: 'both finished');
    expect(e.sending.value, isEmpty);
  });

  test('a server that does not answer leaves everything waiting', () async {
    server.down = true;
    final e = engine();
    await e.run();
    expect(e.waitingFor.value, 'the server');
    expect((await counts()).nextPhotos, 5);
    expect((await counts()).failed, 0);
  });

  test('a session that ended stops the backup and says so', () async {
    server.signedOut = true;
    var told = false;
    final e = engine()..onSignedOut = () => told = true;
    await e.run();
    expect(told, isTrue);
    expect(e.waitingFor.value, 'sign in');
  });

  test('paused sends nothing; switching a folder on adds it', () async {
    settings = settings.copyWith(backupPaused: true);
    await engine().run();
    expect(server.sent, isEmpty);
    settings = settings.copyWith(backupPaused: false);
    settings = settings.withFolder(await phone.folders(), (await phone.folders())[1], true);
    await engine().run();
    expect(server.sent, contains('s0'));
  });

  test('only while charging waits for the charger', () async {
    settings = settings.copyWith(chargingOnly: true);
    var plugged = false;
    final e = BackupEngine(
      db: db,
      media: phone,
      server: server,
      settings: () => settings,
      updateSettings: (change) => settings = change(settings),
      findServer: () async => 'http://192.168.1.20:2283',
      network: () async => net,
      charging: () async => plugged,
      hash: (path) async => 'sum-${path.split('/').last}',
    );
    await e.run();
    expect(server.sent, isEmpty);
    expect(e.waitingFor.value, 'charging');
    plugged = true;
    await e.run();
    expect(server.sent, hasLength(5));
  });

  test('the safety check setting keeps to android\'s minimum', () {
    expect(const AppSettings().checkEveryMinutes, 60);
    expect(AppSettings.fromJson({'checkEvery': 360}).checkEveryMinutes, 360);
    expect(AppSettings.fromJson({'checkEvery': 5}).checkEveryMinutes, 60);
    // The old key only ever held the old default.
    expect(AppSettings.fromJson({'checkEveryMinutes': 15}).checkEveryMinutes, 60);
    expect(AppSettings.fromJson(const AppSettings(checkEveryMinutes: 15).toJson()).checkEveryMinutes, 15);
  });

  test('switching a folder or videos changes the waiting count right away, without a pass', () async {
    settings = settings.copyWith(foldersOn: {'cam', 'shots'});
    final e = engine();
    await e.rescan();
    expect((await db.watchCounts().first).total, 7);
    settings = settings.copyWith(foldersOn: {'cam'});
    await e.rescan();
    expect((await db.watchCounts().first).total, 6, reason: 'screenshots unticked');
    settings = settings.copyWith(backupVideos: false);
    await e.rescan();
    final c = await db.watchCounts().first;
    expect((c.total, c.nextVideos), (5, 0), reason: 'videos switched off');
    expect(server.sent, isEmpty, reason: 'only the phone was read');
  });

  test('with videos off, a pass backs up photos only', () async {
    settings = settings.copyWith(backupVideos: false);
    await engine().run();
    expect(server.sent, isNot(contains('v0')));
    expect(server.sent, containsAll(['c1', 'c2', 'c3', 'c4']));
  });

  test('smaller files first sends photos before videos', () async {
    settings = settings.copyWith(smallFirst: true);
    await engine().run();
    expect(server.sent.last, 'v0');
  });

  test('leaving phlox mid-backup: the file being sent finishes, then it stops for the worker', () async {
    final e = engine();
    server.onSent = () => e.handingOff = true;
    await e.run();
    expect(server.sent, hasLength(1));
    e.handingOff = false;
    server.onSent = null;
    await e.run();
    expect(server.sent, hasLength(5), reason: 'back in phlox, it carries on');
  });

  test('a file gone mid-pass, or one that cannot be read, does not stall the pass', () async {
    phone.missing.add('c2');
    final run = BackupEngine(
      db: db,
      media: phone,
      server: server,
      settings: () => settings,
      updateSettings: (change) => settings = change(settings),
      findServer: () async => 'http://192.168.1.20:2283',
      network: () async => net,
      hash: (path) async => path.endsWith('c3') ? throw const FileSystemException('unreadable') : 'sum-${path.split('/').last}',
    ).run();
    // Used to go round forever, picking the same files again.
    await run.timeout(const Duration(seconds: 5));
    expect(server.sent, unorderedEquals(['c1', 'c4', 'v0']));
    expect((await db.byId('c2'))!.state, BackupState.failed);
    expect((await db.byId('c3'))!.state, BackupState.failed);
  });
}


/// Takes a moment per file, and notes how many go up at once.
class _SlowServer extends FakeServer {
  var _now = 0;
  var most = 0;
  var started = 0;
  var withVideo = 0;
  var _video = false;
  final order = <String>[];
  void Function()? onStart;

  @override
  Future<UploadResult> upload(String address, UploadItem item, void Function(double) progress) async {
    _now++;
    started++;
    order.add(item.id);
    if (item.isVideo) _video = true;
    if (_video) withVideo = withVideo > _now ? withVideo : _now;
    most = most > _now ? most : _now;
    onStart?.call();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    progress(1);
    _now--;
    if (item.isVideo) _video = false;
    sent.add(item.id);
    return Sent('remote-${item.id}');
  }
}
