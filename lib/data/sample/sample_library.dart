import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../models.dart';
import '../repositories.dart';

/// Phase 1 only: a fake library made from the stock photos in assets/sample
/// (free photos from Unsplash via picsum.photos; credits in manifest.json).
///
/// Photos are spread over the last five months with made-up times, so the
/// grid has several month sections. Removed in phase 2.
class SampleLibrary implements PhotoLibrary {
  SampleLibrary({DateTime? now}) : _now = now ?? DateTime.now();

  final DateTime _now;

  /// How many photos land in each month, newest month first.
  static const monthSizes = [14, 12, 9, 8, 5];

  @override
  Future<List<Photo>> loadAll() async {
    final manifest = jsonDecode(await rootBundle.loadString('assets/sample/manifest.json')) as List;
    final rng = Random(7); // fixed seed: the same fake library every launch
    final photos = <Photo>[];
    var i = 0;
    for (var m = 0; m < monthSizes.length; m++) {
      final month = DateTime(_now.year, _now.month - m);
      final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
      final lastDay = m == 0 ? _now.day : daysInMonth;
      for (var k = 0; k < monthSizes[m] && i < manifest.length; k++, i++) {
        final item = manifest[i] as Map<String, dynamic>;
        final taken = DateTime(month.year, month.month, 1 + rng.nextInt(lastDay), 8 + rng.nextInt(13), rng.nextInt(60));
        photos.add(Photo(
          id: item['file'] as String,
          image: AssetImage('assets/sample/${item['file']}'),
          width: item['w'] as int,
          height: item['h'] as int,
          takenAt: taken,
        ));
      }
    }
    return photos;
  }
}

/// Phase 1 only: a backup that looks like it's partway through.
class SampleBackup implements BackupSource {
  @override
  BackupStatus current() => const BackupStatus(done: 31, total: 43, network: 'wi-fi', running: true);
}
