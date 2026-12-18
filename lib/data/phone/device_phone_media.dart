import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:photo_manager/photo_manager.dart';

import '../models.dart';
import '../repositories.dart';

/// The real phone: Android's permissions and media folders.
class DevicePhoneMedia implements PhoneMedia {
  // Photos and videos, with their location kept: without the location
  // permission Android strips GPS from photos as Thread reads them.
  static const _option = PermissionRequestOption(androidPermission: AndroidPermission(type: RequestType.common, mediaLocation: true));

  static MediaAccess _map(PermissionState s) => switch (s) {
        PermissionState.authorized => MediaAccess.all,
        PermissionState.limited => MediaAccess.some,
        _ => MediaAccess.no,
      };

  @override
  Future<MediaAccess> photoAccess() async => _map(await PhotoManager.getPermissionState(requestOption: _option));

  @override
  Future<MediaAccess> askPhotos() async => _map(await PhotoManager.requestPermissionExtend(requestOption: _option));

  @override
  Future<bool> notificationsAllowed() => ph.Permission.notification.isGranted;

  @override
  Future<bool> askNotifications() async => (await ph.Permission.notification.request()).isGranted;

  @override
  Future<bool> backgroundAllowed() => ph.Permission.ignoreBatteryOptimizations.isGranted;

  @override
  Future<bool> askBackground() async => (await ph.Permission.ignoreBatteryOptimizations.request()).isGranted;

  @override
  Future<void> openAppSettings() => PhotoManager.openSetting();

  @override
  Future<List<BackupFolder>> folders() async {
    final paths = await PhotoManager.getAssetPathList(hasAll: false, type: RequestType.common);
    final found = <BackupFolder>[];
    for (final p in paths) {
      final count = await p.assetCountAsync;
      if (count == 0) continue;
      found.add(BackupFolder(id: p.id, name: p.name.toLowerCase(), count: count, camera: p.name.toLowerCase() == 'camera'));
    }
    found.sort((a, b) => a.camera != b.camera ? (a.camera ? -1 : 1) : b.count.compareTo(a.count));
    return found;
  }
}
