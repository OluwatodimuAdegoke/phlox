import 'package:flutter/painting.dart';

/// One photo in the library.
///
/// [image] is a thumbnail: from the Pi (through the picture cache), from
/// the phone for photos not backed up yet, or a bundled sample photo in
/// tests and previews. Screens don't need to know which.
class Photo {
  const Photo({
    required this.id,
    required this.image,
    required this.width,
    required this.height,
    required this.takenAt,
    this.camera,
    this.sizeBytes,
    this.preview,
    this.isVideo = false,
    this.durationMs = 0,
    this.backedUp = true,
    this.place,
  });

  final String id;

  /// Small, for grids.
  final ImageProvider image;

  /// Screen-sized, for the viewer; [image] when there's no bigger one.
  final ImageProvider? preview;
  ImageProvider get big => preview ?? image;
  final bool isVideo;
  final int durationMs;

  /// False for a photo only on the phone, not on the Pi yet.
  final bool backedUp;

  /// "austin, united states", when known.
  final String? place;
  final int width;
  final int height;
  final DateTime takenAt;
  final CameraDetails? camera;
  final int? sizeBytes;

  double get aspectRatio => width <= 0 || height <= 0 ? 1 : width / height;

  /// "0:42" or "1:02:05".
  String get durationLabel {
    final t = Duration(milliseconds: durationMs);
    final m = t.inMinutes.remainder(60), sec = t.inSeconds.remainder(60).toString().padLeft(2, '0');
    return t.inHours > 0 ? '${t.inHours}:${m.toString().padLeft(2, '0')}:$sec' : '$m:$sec';
  }

  /// "pixel 9 · f/1.7 · 1/120 s · iso 50 · 4.2 mb". Numbers and
  /// units are joined by non-breaking spaces so a wrap never strands "mb".
  String get detailsLine {
    final parts = <String>[
      if (camera?.model != null) camera!.model!.toLowerCase(),
      if (camera?.fNumber != null) 'f/${camera!.fNumber}',
      if (camera?.exposure != null) '${camera!.exposure}\u00A0s',
      if (camera?.iso != null) 'iso\u00A0${camera!.iso}',
      if (sizeBytes != null) '${(sizeBytes! / 1e6).toStringAsFixed(1)}\u00A0mb',
      if (camera == null) '$width\u00A0×\u00A0$height',
    ];
    return parts.join(' · ');
  }
}

/// What the camera recorded (EXIF). Every field may be missing.
class CameraDetails {
  const CameraDetails({this.model, this.fNumber, this.exposure, this.iso});

  final String? model;
  final double? fNumber;

  /// Shutter speed as shown, e.g. "1/120".
  final String? exposure;
  final int? iso;
}

/// Photos taken in one calendar month, newest first.
class MonthGroup {
  const MonthGroup({required this.year, required this.month, required this.photos});

  final int year;
  final int month;
  final List<Photo> photos;

  String get key => '$year-$month';

  static const _names = [
    'january', 'february', 'march', 'april', 'may', 'june',
    'july', 'august', 'september', 'october', 'november', 'december',
  ];

  /// "december", or "december 2025" when it isn't the current year.
  String label(DateTime now) => year == now.year ? _names[month - 1] : '${_names[month - 1]} $year';

  /// Three-letter label for the month ruler: "dec", or "dec 25" in other years.
  String shortLabel(DateTime now) {
    final s = _names[month - 1].substring(0, 3);
    return year == now.year ? s : "$s ${(year % 100).toString().padLeft(2, '0')}";
  }

  /// Group photos into months, newest month first.
  static List<MonthGroup> group(List<Photo> photos) {
    final sorted = [...photos]..sort((a, b) => b.takenAt.compareTo(a.takenAt));
    final groups = <MonthGroup>[];
    for (final p in sorted) {
      final last = groups.isEmpty ? null : groups.last;
      if (last != null && last.year == p.takenAt.year && last.month == p.takenAt.month) {
        last.photos.add(p);
      } else {
        groups.add(MonthGroup(year: p.takenAt.year, month: p.takenAt.month, photos: [p]));
      }
    }
    return groups;
  }
}

/// What the backup is doing right now.
class BackupStatus {
  const BackupStatus({
    required this.done,
    required this.total,
    required this.network,
    required this.running,
    this.route = '',
    this.uploading,
    this.uploadProgress = 0,
    this.nextPhotos = 0,
    this.nextVideos = 0,
    this.failed = 0,
    this.failReason = '',
    this.doneToday = 0,
    this.onServer = 0,
    this.phoneOnly = 0,
    this.lastFinished,
    this.waitingFor,
    this.uploadingName,
    this.uploadingIds = const {},
    this.uploadingFiles = const [],
  });

  /// Every file going up now, each with its own progress.
  final List<UploadingFile> uploadingFiles;

  /// Every file going up now ([uploading] is the first of them).
  final Set<String> uploadingIds;

  /// Why nothing is uploading right now ("wi-fi", "the server"), if so.
  final String? waitingFor;

  /// The file name of [uploading].
  final String? uploadingName;

  final int done;
  final int total;

  /// "wi-fi" or "mobile data"
  final String network;
  final bool running;

  /// The address in use ("192.168.1.20:2283"), or empty.
  final String route;

  /// The photo uploading now, and how far along it is (0 to 1).
  final Photo? uploading;
  final double uploadProgress;

  final int nextPhotos;
  final int nextVideos;
  final int failed;
  final String failReason;
  final int doneToday;
  final int onServer;
  final int phoneOnly;
  final DateTime? lastFinished;

  double get progress => total == 0 ? 1 : done / total;

  String get label => total == 0
      ? (waitingFor != null ? 'waiting for $waitingFor' : 'nothing to back up yet')
      : done >= total
          ? 'all backed up'
      : !running
          ? 'paused · $done of $total'
          : waitingFor != null
              ? 'waiting for $waitingFor · $done of $total'
              : 'backing up · $done of $total';

  BackupStatus copyWith({bool? running, int? failed, int? nextPhotos}) => BackupStatus(
        done: done,
        total: total,
        network: network,
        running: running ?? this.running,
        route: route,
        uploading: uploading,
        uploadProgress: uploadProgress,
        nextPhotos: nextPhotos ?? this.nextPhotos,
        nextVideos: nextVideos,
        failed: failed ?? this.failed,
        failReason: failReason,
        doneToday: doneToday,
        onServer: onServer,
        phoneOnly: phoneOnly,
        lastFinished: lastFinished,
        waitingFor: waitingFor,
        uploadingName: uploadingName,
        uploadingIds: uploadingIds,
        uploadingFiles: uploadingFiles,
      );
}

/// A file going up now, for the backup screen.
class UploadingFile {
  const UploadingFile({required this.id, required this.name, required this.progress, this.photo, this.sizeBytes});
  final String id;
  final String name;

  /// 0 to 1.
  final double progress;

  /// Its thumbnail, once loaded.
  final Photo? photo;
  final int? sizeBytes;
}

/// A folder on the phone ("camera", "screenshots") and how many photos it has.
class BackupFolder {
  const BackupFolder({required this.id, required this.name, required this.count, this.camera = false, this.where});

  /// The camera's own folder: backed up unless you turn it off.
  final bool camera;

  final String id;
  final String name;
  final int count;

  /// Where it is on the phone ("dcim/screenshots"), or null if unknown.
  /// Android treats same-named folders in different places as different
  /// folders; this tells them apart.
  final String? where;
}

/// What to show under a folder's name: where it is when another folder has
/// the same name, then how many photos.
String folderNote(BackupFolder f, List<BackupFolder> all, String count) {
  final twin = all.any((o) => o.id != f.id && o.name == f.name);
  return twin && f.where != null ? '${f.where} · $count' : count;
}

/// A photo or video file on the phone, as the backup sees it.
class PhoneFile {
  const PhoneFile({required this.id, required this.folderId, required this.name, required this.createdAt, required this.modifiedAt, this.isVideo = false, this.durationMs = 0});

  final String id;
  final String folderId;
  final String name;
  final DateTime createdAt;
  final DateTime modifiedAt;
  final bool isVideo;
  final int durationMs;
}

/// Whether Phlox may read the phone's photos and videos.
enum MediaAccess {
  /// Not allowed (or not asked yet).
  no,

  /// Only the photos picked in Android's "select photos" (Android 14+).
  some,

  all,
}

/// The result of trying a server address.
class ServerCheck {
  const ServerCheck({required this.ok, this.version, this.millis, this.error});

  final bool ok;
  final String? version;
  final int? millis;
  final String? error;
}

/// An album: a name and its photos, newest first.
class Album {
  const Album({required this.id, required this.name, required this.photos});

  final String id;
  final String name;
  final List<Photo> photos;

  Photo? get cover => photos.isEmpty ? null : photos.first;
}

/// Everything the Library tab lists, apart from favorites (which change
/// as you use the app, so they have their own provider).
class Collections {
  const Collections({
    required this.albums,
    required this.videos,
    required this.phoneOnly,
    required this.archive,
    required this.trash,
    this.favorites,
  });

  /// Favorite photo ids; null where the source keeps them separately.
  final Set<String>? favorites;

  final List<Album> albums;
  final List<Photo> videos;

  /// On this phone and not backed up yet.
  final List<Photo> phoneOnly;
  final List<Photo> archive;
  final List<Photo> trash;
}

/// Search filters, as picked under the search box.
enum SearchWhen { any, thisMonth, last3Months, thisYear }

enum SearchType { photos, videos, all }

class SearchFilters {
  const SearchFilters({this.when = SearchWhen.any, this.type = SearchType.photos, this.place});

  final SearchWhen when;
  final SearchType type;

  /// "austin, united states", or null for anywhere.
  final String? place;

  @override
  bool operator ==(Object other) => other is SearchFilters && other.when == when && other.type == type && other.place == place;

  @override
  int get hashCode => Object.hash(when, type, place);

  SearchFilters copyWith({SearchWhen? when, SearchType? type, String? Function()? place}) =>
      SearchFilters(when: when ?? this.when, type: type ?? this.type, place: place == null ? this.place : place());

  bool keeps(Photo p, DateTime now) =>
      (place == null || p.place == place) &&
      switch (when) {
        SearchWhen.any => true,
        SearchWhen.thisMonth => p.takenAt.year == now.year && p.takenAt.month == now.month,
        SearchWhen.last3Months => !p.takenAt.isBefore(DateTime(now.year, now.month - 2)),
        SearchWhen.thisYear => p.takenAt.year == now.year,
      };

  bool keepsType(Photo p) => switch (type) {
        SearchType.photos => !p.isVideo,
        SearchType.videos => p.isVideo,
        SearchType.all => true,
      };
}

/// Tidies a typed server address: trims it and adds "http://" when no
/// scheme was typed ("192.168.1.20:2283" -> "http://192.168.1.20:2283").
/// An address without its "http://": "192.168.1.20:2283".
String shortAddress(String a) => a.replaceFirst(RegExp(r'^https?://'), '');

String normalizeAddress(String typed) {
  final a = typed.trim().replaceAll(RegExp(r'/+$'), '');
  if (a.isEmpty) return a;
  return RegExp(r'^https?://', caseSensitive: false).hasMatch(a) ? a : 'http://$a';
}

/// How full the server's disk is, and your Immich quota if you have one.
class ServerSpace {
  const ServerSpace({required this.used, required this.total, this.quota, this.quotaUsed});

  /// Bytes on the disk Immich keeps photos on.
  final int used;
  final int total;

  /// Your account's limit, if the admin set one.
  final int? quota;
  final int? quotaUsed;

  int get free => (total - used).clamp(0, total);
  double get fraction => total == 0 ? 0 : (used / total).clamp(0, 1);
}

/// "412 gb", "1.2 tb", "820 mb".
String bytesText(int bytes) {
  if (bytes >= 1e12) return '${(bytes / 1e12).toStringAsFixed(1)}\u00A0tb';
  if (bytes >= 1e9) return '${(bytes / 1e9).round()}\u00A0gb';
  return '${(bytes / 1e6).round()}\u00A0mb';
}
