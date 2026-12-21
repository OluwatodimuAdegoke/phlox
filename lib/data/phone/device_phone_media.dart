import 'package:flutter/services.dart';
import 'dart:io';

import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:photo_manager/photo_manager.dart';

import '../models.dart';
import '../repositories.dart';

/// The real phone: Android's permissions and media folders.
class DevicePhoneMedia implements PhoneMedia {
  /// [background]: in the hidden engine there's no screen, and the photo
  /// library's own permission check needs one; there, access is read
  /// through permission_handler and the library's check is switched off
  /// (see [forBackground]).
  DevicePhoneMedia({this.background = false});

  final bool background;

  /// Set up for the hidden engine.
  static Future<DevicePhoneMedia> forBackground() async {
    await PhotoManager.setIgnorePermissionCheck(true);
    return DevicePhoneMedia(background: true);
  }

  // Photos and videos, with their location kept: without the location
  // permission Android strips GPS from photos as Phlox reads them.
  static const _option = PermissionRequestOption(androidPermission: AndroidPermission(type: RequestType.common, mediaLocation: true));

  static MediaAccess _map(PermissionState s) => switch (s) {
        PermissionState.authorized => MediaAccess.all,
        PermissionState.limited => MediaAccess.some,
        _ => MediaAccess.no,
      };

  @override
  Future<MediaAccess> photoAccess() async {
    if (!background) return _map(await PhotoManager.getPermissionState(requestOption: _option));
    final status = await ph.Permission.photos.status;
    return status.isGranted
        ? MediaAccess.all
        : status.isLimited
            ? MediaAccess.some
            : MediaAccess.no;
  }

  @override
  Future<MediaAccess> askPhotos() async => _map(await PhotoManager.requestPermissionExtend(requestOption: _option));

  @override
  Future<bool> notificationsAllowed() => ph.Permission.notification.isGranted;

  @override
  Future<bool> askNotifications() async => (await ph.Permission.notification.request()).isGranted;

  static const _manage = MethodChannel('phlox/manage');

  @override
  Future<bool?> trashWithoutAsking() => _manage.invokeMethod<bool>('allowed');

  @override
  Future<void> openTrashWithoutAsking() => _manage.invokeMethod<void>('open');

  @override
  Future<bool> backgroundAllowed() => ph.Permission.ignoreBatteryOptimizations.isGranted;

  @override
  Future<bool> askBackground() async => (await ph.Permission.ignoreBatteryOptimizations.request()).isGranted;

  @override
  Future<void> openAppSettings() => PhotoManager.openSetting();

  @override
  Future<List<BackupFolder>> folders({bool places = false}) async {
    final paths = await PhotoManager.getAssetPathList(hasAll: false, type: RequestType.common);
    final found = <BackupFolder>[];
    for (final p in paths) {
      final count = await p.assetCountAsync;
      if (count == 0) continue;
      found.add(BackupFolder(id: p.id, name: p.name.toLowerCase(), count: count, camera: p.name.toLowerCase() == 'camera', where: places ? await _where(p) : null));
    }
    found.sort((a, b) => a.camera != b.camera ? (a.camera ? -1 : 1) : b.count.compareTo(a.count));
    return found;
  }

  /// The folder's place on the phone, from one of its files
  /// ("DCIM/Screenshots/" -> "dcim/screenshots").
  static Future<String?> _where(AssetPathEntity p) async {
    try {
      final first = await p.getAssetListRange(start: 0, end: 1);
      final path = first.isEmpty ? null : first.first.relativePath;
      if (path == null || path.isEmpty) return null;
      return path.toLowerCase().replaceAll(RegExp(r'/+$'), '');
    } on Object {
      return null;
    }
  }

  @override
  Future<List<PhoneFile>> files(String folderId) async {
    final path = await AssetPathEntity.fromId(folderId, type: RequestType.common);
    final count = await path.assetCountAsync;
    final out = <PhoneFile>[];
    // In pages, so a folder of thousands doesn't arrive in one go.
    for (var start = 0; start < count; start += 500) {
      final page = await path.getAssetListRange(start: start, end: start + 500 > count ? count : start + 500);
      for (final a in page) {
        out.add(PhoneFile(
          id: a.id,
          folderId: folderId,
          name: a.title ?? await a.titleAsync,
          createdAt: a.createDateTime,
          modifiedAt: a.modifiedDateTime,
          isVideo: a.type == AssetType.video,
          durationMs: a.duration * 1000,
        ));
      }
    }
    return out;
  }

  @override
  Future<List<PhoneFile>> filesSince(String folderId, DateTime since) async {
    final filter = FilterOptionGroup(createTimeCond: DateTimeCond(min: since, max: DateTime.now().add(const Duration(days: 1))));
    final AssetPathEntity path;
    try {
      path = await AssetPathEntity.fromId(folderId, type: RequestType.common, filterOption: filter);
    } on StateError {
      // Android finds no such folder when nothing in it is that new.
      return const [];
    }
    final count = await path.assetCountAsync;
    final page = await path.getAssetListRange(start: 0, end: count);
    return [
      for (final a in page)
        PhoneFile(
          id: a.id,
          folderId: folderId,
          name: a.title ?? await a.titleAsync,
          createdAt: a.createDateTime,
          modifiedAt: a.modifiedDateTime,
          isVideo: a.type == AssetType.video,
          durationMs: a.duration * 1000,
        ),
    ];
  }

  @override
  Future<String?> pathOf(String id) async => (await (await AssetEntity.fromId(id))?.originFile)?.path;

  @override
  Future<Uint8List?> thumbnail(String id, {int size = 132}) async => (await AssetEntity.fromId(id))?.thumbnailDataWithSize(ThumbnailSize.square(size), quality: 80);

  @override
  Future<Uint8List?> preview(String id) async {
    final a = await AssetEntity.fromId(id);
    if (a == null) return null;
    final long = a.width >= a.height;
    final w = long ? 1440 : (1440 * a.width / (a.height == 0 ? 1 : a.height)).round();
    final h = long ? (1440 * a.height / (a.width == 0 ? 1 : a.width)).round() : 1440;
    return a.thumbnailDataWithSize(ThumbnailSize(w, h), quality: 90);
  }

  @override
  Future<void> saveToGallery(File file, String name, {required bool isVideo}) async {
    if (isVideo) {
      await PhotoManager.editor.saveVideo(file, title: name, relativePath: 'Pictures/Phlox');
    } else {
      await PhotoManager.editor.saveImageWithPath(file.path, title: name, relativePath: 'Pictures/Phlox');
    }
  }

  @override
  Future<List<String>> delete(List<String> ids) => PhotoManager.editor.deleteWithIds(ids);

  @override
  Future<List<String>> trash(List<String> ids) async {
    final found = [for (final id in ids) ?await AssetEntity.fromId(id)];
    if (found.isEmpty) return const [];
    try {
      return await PhotoManager.editor.android.moveToTrash(found);
    } on PlatformException {
      // No recycle bin before Android 11: Android's own delete, which asks.
      return delete([for (final a in found) a.id]);
    }
  }
}
