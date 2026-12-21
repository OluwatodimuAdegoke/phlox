import 'dart:io';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../models.dart';
import '../repositories.dart';

/// For tests and previews: a fake library made from the stock photos in assets/sample
/// (free photos from Unsplash via picsum.photos; credits in manifest.json).
/// They're read from the project folder, not bundled, so the app doesn't
/// carry them: this only works in `flutter test`, run from the project root.
///
/// Photos are spread over the last five months with made-up times, so the
/// grid has several month sections.
class SampleLibrary implements PhotoLibrary {
  SampleLibrary({DateTime? now}) : _now = now ?? DateTime.now();

  final DateTime _now;

  /// How many photos land in each month, newest month first.
  static const monthSizes = [14, 12, 9, 8, 5];

  @override
  Future<List<Photo>> loadAll() async {
    final manifest = jsonDecode(File('assets/sample/manifest.json').readAsStringSync()) as List;
    final rng = Random(7); // fixed seed: the same fake library every launch
    final photos = <Photo>[];
    var i = 0;
    const cameras = [
      CameraDetails(model: 'Pixel 9', fNumber: 1.7, exposure: '1/120', iso: 50),
      CameraDetails(model: 'Pixel 9', fNumber: 2.2, exposure: '1/60', iso: 200),
      CameraDetails(model: 'Galaxy S24', fNumber: 1.8, exposure: '1/250', iso: 64),
    ];
    for (var m = 0; m < monthSizes.length; m++) {
      final month = DateTime(_now.year, _now.month - m);
      final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
      final lastDay = m == 0 ? _now.day : daysInMonth;
      // Photos come in bursts: a few days a month, several photos each.
      final days = List.generate(3, (_) => 1 + rng.nextInt(lastDay));
      for (var k = 0; k < monthSizes[m] && i < manifest.length; k++, i++) {
        final item = manifest[i] as Map<String, dynamic>;
        final day = days[k % days.length];
        final taken = DateTime(month.year, month.month, day, 9 + rng.nextInt(11), rng.nextInt(60));
        photos.add(Photo(
          id: item['file'] as String,
          image: MemoryImage(File('assets/sample/${item['file']}').readAsBytesSync()),
          width: item['w'] as int,
          height: item['h'] as int,
          takenAt: taken,
          camera: cameras[rng.nextInt(cameras.length)],
          sizeBytes: 2000000 + rng.nextInt(4000000),
        ));
      }
    }
    return photos;
  }
}

/// For tests and previews: a backup that looks like it's partway through.
class SampleBackup implements BackupSource {
  SampleBackup({this.uploading});

  /// The photo shown as uploading now.
  final Photo? uploading;

  @override
  BackupStatus current() => BackupStatus(
        done: 31,
        total: 43,
        network: 'wi-fi',
        running: true,
        uploading: uploading,
        uploadProgress: 0.68,
        nextPhotos: 9,
        failed: 2,
        failReason: 'server timed out',
        doneToday: 31,
        onServer: 36,
        phoneOnly: 12,
        lastFinished: DateTime(2026, 12, 17, 14, 2),
      );
}

/// For tests and previews: a phone that says yes to everything it's asked.
class SampleMedia implements PhoneMedia {
  var photos = MediaAccess.no;
  var notifications = false;
  var background = false;

  @override
  Future<MediaAccess> photoAccess() async => photos;
  @override
  Future<MediaAccess> askPhotos() async => photos = MediaAccess.all;
  @override
  Future<bool> notificationsAllowed() async => notifications;
  @override
  Future<bool> askNotifications() async => notifications = true;
  var trashAsks = false;
  @override
  Future<bool?> trashWithoutAsking() async => trashAsks;
  @override
  Future<void> openTrashWithoutAsking() async => trashAsks = true;
  @override
  Future<bool> backgroundAllowed() async => background;
  @override
  Future<bool> askBackground() async => background = true;
  @override
  Future<void> openAppSettings() async {}

  @override
  Future<List<BackupFolder>> folders({bool places = false}) async => const [
        BackupFolder(id: 'camera', name: 'camera', count: 41, camera: true),
        BackupFolder(id: 'screenshots', name: 'screenshots', count: 4),
        BackupFolder(id: 'whatsapp', name: 'whatsapp images', count: 3),
      ];

  @override
  Future<List<PhoneFile>> files(String folderId) async => const [];
  @override
  Future<List<PhoneFile>> filesSince(String folderId, DateTime since) async => [for (final f in await files(folderId)) if (!f.createdAt.isBefore(since)) f];
  @override
  Future<String?> pathOf(String id) async => null;
  @override
  Future<Uint8List?> thumbnail(String id, {int size = 132}) async => null;

  @override
  Future<Uint8List?> preview(String id) async => null;

  @override
  Future<void> saveToGallery(File file, String name, {required bool isVideo}) async {}

  @override
  Future<List<String>> delete(List<String> ids) async => const [];

  @override
  Future<List<String>> trash(List<String> ids) async => const [];
}

/// For tests and previews: a server that answers like the Pi does.
class SampleServer implements ServerSource {
  var _signedIn = true;
  String? _email = 'you@example.com';

  /// For tests: whether the next session check says it ended.
  var sessionEnds = false;

  @override
  Future<ServerCheck> check(String address) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final a = normalizeAddress(address);
    final host = Uri.tryParse(a)?.host ?? '';
    if (host.isEmpty) return const ServerCheck(ok: false, error: 'add an address, like 192.168.1.20:2283');
    return ServerCheck(ok: true, version: '3.4.2', millis: a.contains('local') || a.contains('192.168') || a.contains('10.') ? 12 : 84);
  }

  @override
  Future<String?> signIn(String address, String email, String password) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!email.contains('@')) return 'that email doesn\'t look right';
    if (password.isEmpty) return 'enter your password';
    _signedIn = true;
    _email = email;
    sessionEnds = false;
    return null;
  }

  @override
  Future<bool?> stillSignedIn(String address) async {
    if (sessionEnds) _signedIn = false;
    return _signedIn;
  }

  @override
  Future<void> signOut(String? address) async {
    _signedIn = false;
    _email = null;
  }

  @override
  Future<String?> get account async => _signedIn ? 'sample|$_email' : null;

  @override
  Future<String?> get signedInAs async => _signedIn ? _email : null;

}
