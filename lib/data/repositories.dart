import 'models.dart';

/// Where photos come from. Phase 1: [SampleLibrary]. Phase 2: Immich plus
/// the phone database.
abstract interface class PhotoLibrary {
  Future<List<Photo>> loadAll();
}

/// Where the backup status comes from. Phase 1: a fixed sample.
/// Phase 2: the Kotlin uploader.
abstract interface class BackupSource {
  BackupStatus current();
}
