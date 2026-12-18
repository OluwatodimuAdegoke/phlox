import 'package:flutter/painting.dart';

/// One photo in the library.
///
/// In phase 1 [image] points at a bundled sample photo. In phase 2 it will
/// come from Immich (a thumbnail URL with the API key), and nothing that
/// shows photos needs to change.
class Photo {
  const Photo({
    required this.id,
    required this.image,
    required this.width,
    required this.height,
    required this.takenAt,
    this.camera,
    this.sizeBytes,
  });

  final String id;
  final ImageProvider image;
  final int width;
  final int height;
  final DateTime takenAt;
  final CameraDetails? camera;
  final int? sizeBytes;

  double get aspectRatio => width / height;

  /// "samsung s25 ultra · f/1.7 · 1/120 s · iso 50 · 4.2 mb". Numbers and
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
  const BackupStatus({required this.done, required this.total, required this.network, required this.running});

  final int done;
  final int total;

  /// "wi-fi" or "mobile data"
  final String network;
  final bool running;

  double get progress => total == 0 ? 1 : done / total;

  String get label => running ? 'backing up · $done of $total' : (done >= total ? 'all backed up' : 'paused · $done of $total');
}
