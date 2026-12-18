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

/// Albums and the Library's lists. Phase 1: [SampleCollections].
/// Phase 2: Immich albums, trash and archive, plus the phone database.
abstract interface class CollectionsSource {
  Future<Collections> load(List<Photo> photos, BackupStatus backup);

  /// Photo ids marked favorite when the app starts.
  Set<String> initialFavorites();
}

/// Smart search: photos that match a description, closest first.
/// Phase 1: [SampleSearch] (keywords). Phase 2: Immich's smart search.
abstract interface class SearchSource {
  Future<List<Photo>> search(String query, SearchFilters filters, List<Photo> photos);
}
