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

  /// Takes photos out of the trash, back into the library.
  Future<void> restore(Set<String> ids);

  /// Deletes photos in the trash for good, from the server too.
  Future<void> deleteForGood(Set<String> ids);
}

/// Smart search: photos that match a description, closest first.
/// Phase 1: [SampleSearch] (keywords). Phase 2: Immich's smart search.
abstract interface class SearchSource {
  Future<List<Photo>> search(String query, SearchFilters filters, List<Photo> photos);
}

/// Talks to the Immich server about the connection itself. Phase 1:
/// [SampleServer]. Phase 2: [ImmichServer].
abstract interface class ServerSource {
  /// Tries an address: is Immich there, which version, how fast.
  Future<ServerCheck> check(String address);

  /// Signs in at [address] and keeps the login session on the phone (never
  /// the password). Returns an error to show, or null when it worked.
  Future<String?> signIn(String address, String email, String password);

  /// Whether the kept session still works: true yes, false it ended (it is
  /// then forgotten), null couldn't tell (no answer).
  Future<bool?> stillSignedIn(String address);

  /// Forgets the session, and ends it on the server when [address] answers.
  Future<void> signOut(String? address);

  Future<bool> get hasSession;

  /// The email of the account signed in, if any.
  Future<String?> get signedInAs;

  /// Whether the graph helper on the Pi answers; null while there is none.
  bool? get helperRunning;
}
