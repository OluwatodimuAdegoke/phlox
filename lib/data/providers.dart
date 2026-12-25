import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'graph_models.dart';
import 'library/helper_graph.dart';
import 'models.dart';
import 'repositories.dart';
import 'settings/settings.dart' show storeProvider;
import 'sample/sample_collections.dart';
import 'sample/sample_graph.dart';
import 'sample/sample_library.dart';
import 'sample/sample_search.dart';

/// The sources: samples here, the real ones set in main.dart. Screens only ever read
/// the providers below them.
final photoLibraryProvider = Provider<PhotoLibrary>((ref) => SampleLibrary());
final backupSourceProvider = Provider<BackupSource>((ref) => SampleBackup());
final serverSourceProvider = Provider<ServerSource>((ref) => SampleServer());
final graphSourceProvider = Provider<GraphSource>((ref) => SampleGraph());
final collectionsSourceProvider = Provider<CollectionsSource>((ref) => SampleCollections());
final searchSourceProvider = Provider<SearchSource>((ref) => SampleSearch());
final phoneMediaProvider = Provider<PhoneMedia>((ref) => SampleMedia());

/// The phone's folders with photos in them. Refresh after access changes.
final phoneFoldersProvider = FutureProvider<List<BackupFolder>>((ref) async {
  final media = ref.watch(phoneMediaProvider);
  if (await media.photoAccess() == MediaAccess.no) return const [];
  return media.folders(places: true);
});

/// The email of the Immich account signed in.
final signedInAsProvider = FutureProvider<String?>((ref) => ref.watch(serverSourceProvider).signedInAs);

/// Pictures kept from the Pi: how much space, and clearing them. None
/// with the sample library.
typedef PictureStorage = ({Future<int> Function() usage, Future<void> Function() clear, int limit});
final pictureStorageProvider = Provider<PictureStorage?>((ref) => null);
final pictureUsageProvider = FutureProvider.autoDispose<int?>((ref) async => ref.watch(pictureStorageProvider)?.usage());

/// How full the server is; sample numbers with the sample library.
final serverSpaceProvider = FutureProvider.autoDispose<ServerSpace?>((ref) async => const ServerSpace(used: 412000000000, total: 931000000000));

/// The last server storage numbers seen, kept on the phone, so the backup
/// screen shows them at once (even with the Pi out of reach) while it asks
/// again.
class LastServerSpace extends Notifier<ServerSpace?> {
  static const _key = 'serverSpace';

  @override
  ServerSpace? build() {
    final raw = ref.watch(storeProvider).getString(_key);
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return ServerSpace(used: j['used'] as int, total: j['total'] as int, quota: j['quota'] as int?, quotaUsed: j['quotaUsed'] as int?);
    } on Object {
      return null;
    }
  }

  void set(ServerSpace space) {
    state = space;
    ref.read(storeProvider).setString(_key, jsonEncode({'used': space.used, 'total': space.total, 'quota': space.quota, 'quotaUsed': space.quotaUsed}));
  }

  /// Asks the server now (Phlox opened), so the numbers are fresh by the
  /// time the backup screen shows them.
  void refresh() {
    ProviderSubscription<AsyncValue<ServerSpace?>>? sub;
    sub = ref.listen(serverSpaceProvider, (_, now) {
      if (now.isLoading) return;
      sub?.close();
      final fresh = now.value;
      if (fresh != null) set(fresh);
    }, fireImmediately: true);
  }
}

final lastServerSpaceProvider = NotifierProvider<LastServerSpace, ServerSpace?>(LastServerSpace.new);

/// Where a video plays from: a file on the phone or a stream from the Pi.
typedef VideoSource = ({Uri uri, Map<String, String> headers, bool isFile});

/// Finds a video's source; none with the sample library.
final videoSourceProvider = Provider<Future<VideoSource?> Function(Photo video)>((ref) => (_) async => null);

/// Counts up when the library changes, so the lists below reload. Never
/// with the sample library.
final libraryVersionProvider = StreamProvider<int>((ref) => const Stream.empty());

/// Every photo, newest first.
final photosProvider = FutureProvider<List<Photo>>((ref) async {
  ref.watch(libraryVersionProvider);
  final photos = await ref.watch(photoLibraryProvider).loadAll();
  return photos..sort((a, b) => b.takenAt.compareTo(a.takenAt));
});

/// Photos grouped by month, newest month first.
final monthsProvider = FutureProvider<List<MonthGroup>>((ref) async {
  // Photos just moved to the trash leave at once, before the library reloads.
  final gone = ref.watch(removedNowProvider);
  final photos = await ref.watch(photosProvider.future);
  return MonthGroup.group(gone.isEmpty ? photos : [for (final p in photos) if (!gone.contains(p.id)) p]);
});

/// The photo graph, laid out and ready to draw.
/// The graph helper's status and rebuild button; none with the sample
/// library.
final helperGraphProvider = Provider<HelperGraph?>((ref) => null);

/// Whether the graph helper on the Pi answers; null while there is none
/// (the sample library pretends it runs).
final helperRunningProvider = FutureProvider.autoDispose<bool?>((ref) async => true);

/// Forgets everything kept on the phone about an account: the copy of its
/// library, pictures, downloads, the graph, and which photos it has (so a
/// new account backs them up again). Nothing with the sample library.
final forgetAccountProvider = Provider<Future<void> Function()>((ref) => () async {});

final graphProvider = FutureProvider<PhotoGraph>((ref) async {
  final source = ref.watch(graphSourceProvider);
  final sub = source.updated.listen((_) => ref.invalidateSelf());
  ref.onDispose(sub.cancel);
  final photos = await ref.watch(photosProvider.future);
  return source.load(photos);
});

/// The backup: progress, queue and folders. Pause, resume and retry
/// only change it in memory here; the real one (LiveBackupNotifier) tells the engine.
class BackupNotifier extends Notifier<BackupStatus> {
  @override
  BackupStatus build() {
    final s = ref.watch(backupSourceProvider).current();
    // The newest photo stands in for the one uploading now.
    final photos = ref.watch(photosProvider).value;
    if (s.uploading != null || photos == null || photos.isEmpty) return s;
    return BackupStatus(
      done: s.done,
      total: s.total,
      network: s.network,
      running: s.running,
      route: s.route,
      uploading: photos.first,
      uploadProgress: s.uploadProgress,
      nextPhotos: s.nextPhotos,
      nextVideos: s.nextVideos,
      failed: s.failed,
      failReason: s.failReason,
      doneToday: s.doneToday,
      onServer: s.onServer,
      phoneOnly: s.phoneOnly,
      lastFinished: s.lastFinished,
      waitingFor: s.waitingFor,
      uploadingName: s.uploadingName,
      uploadingIds: s.uploadingIds,
      uploadingFiles: s.uploadingFiles,
    );
  }

  void pause() => state = state.copyWith(running: false);
  void resume() => state = state.copyWith(running: true);

  /// Puts the failed ones back in the queue.
  void retry() => state = state.copyWith(failed: 0, nextPhotos: state.nextPhotos + state.failed);

  /// Backs up this phone photo next ("back up now" in the viewer).
  void backUpNow(String phoneId) {}
}

final backupStatusProvider = NotifierProvider<BackupNotifier, BackupStatus>(BackupNotifier.new);

/// Albums and the Library's lists.
final collectionsProvider = FutureProvider<Collections>((ref) async {
  final photos = await ref.watch(photosProvider.future);
  // Only the count waiting, not the whole backup status: that changes with
  // every percent uploaded, and the lists would reload each time.
  return ref.watch(collectionsSourceProvider).load(photos, waiting: ref.watch(backupStatusProvider.select((b) => b.total - b.done)));
});

/// Favorite photo ids: Immich's favorite flag, changed at once on screen
/// and put back if the server refuses.
class FavoritesNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => ref.watch(collectionsProvider).value?.favorites ?? ref.watch(collectionsSourceProvider).initialFavorites();

  /// Shown at once; put back if the server refuses.
  Future<void> toggle(String id) async {
    final on = !state.contains(id);
    final before = state;
    state = on ? {...state, id} : ({...state}..remove(id));
    try {
      await ref.read(collectionsSourceProvider).setFavorite({id}, on);
    } on Object {
      if (ref.mounted) state = before;
    }
  }
}

final favoritesProvider = NotifierProvider<FavoritesNotifier, Set<String>>(FavoritesNotifier.new);

/// Favorite photos, newest first.
final favoritePhotosProvider = Provider<List<Photo>>((ref) {
  final ids = ref.watch(favoritesProvider);
  return (ref.watch(photosProvider).value ?? const <Photo>[]).where((p) => ids.contains(p.id)).toList();
});

/// One search: the words and the filters.
typedef SearchQuery = ({String text, SearchFilters filters});

/// Search results, closest first.
final searchResultsProvider = FutureProvider.autoDispose.family<List<Photo>, SearchQuery>((ref, q) async {
  final photos = await ref.watch(photosProvider.future);
  return ref.watch(searchSourceProvider).search(q.text, q.filters, photos);
});

/// Recent searches, newest first, saved on the phone. They start empty;
/// the sample library starts with a few examples.
class RecentSearchesNotifier extends Notifier<List<String>> {
  static const _key = 'recent_searches';

  @override
  List<String> build() {
    final raw = ref.watch(storeProvider).getString(_key);
    if (raw == null) return ref.watch(photoLibraryProvider) is SampleLibrary ? const ['mountains', 'city at night', 'the sea'] : const [];
    try {
      return [for (final s in jsonDecode(raw) as List) if (s is String) s];
    } on Object {
      return const [];
    }
  }

  void add(String q) {
    final t = q.trim();
    if (t.isEmpty) return;
    state = [t, ...state.where((s) => s != t)].take(6).toList();
    ref.read(storeProvider).setString(_key, jsonEncode(state));
  }

  void clear() {
    state = const [];
    ref.read(storeProvider).setString(_key, '[]');
  }
}

final recentSearchesProvider = NotifierProvider<RecentSearchesNotifier, List<String>>(RecentSearchesNotifier.new);

/// Photos that have left the trash this session (restored or deleted for
/// good), so the Trash list updates without reloading.
class TrashNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  Future<void> restore(Set<String> ids) async {
    await ref.read(collectionsSourceProvider).restore(ids);
    state = {...state, ...ids};
    ref.read(removedNowProvider.notifier).undo(ids);
  }

  Future<void> deleteForGood(Set<String> ids) async {
    await ref.read(collectionsSourceProvider).deleteForGood(ids);
    state = {...state, ...ids};
  }

  /// Moved to the trash again (after a restore): shown there again.
  void trashedAgain(Set<String> ids) {
    if (ids.any(state.contains)) state = state.difference(ids);
  }
}

final trashGoneProvider = NotifierProvider<TrashNotifier, Set<String>>(TrashNotifier.new);

/// Photos moved to the trash or deleted from the phone this session, so
/// open albums and clusters drop them at once instead of on reopening.
class RemovedNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void add(Set<String> ids) {
    if (ids.isNotEmpty) state = {...state, ...ids};
  }

  void undo(Set<String> ids) => state = state.difference(ids);
}

final removedNowProvider = NotifierProvider<RemovedNotifier, Set<String>>(RemovedNotifier.new);

/// How many days the server keeps trashed photos; 30 with the sample
/// library.
final serverTrashDaysProvider = FutureProvider.autoDispose<int?>((ref) async => 30);

/// The trash's days: the server's answer, kept on the phone so it shows
/// at once (and with the Pi out of reach). Null until it has answered once.
final trashDaysProvider = Provider.autoDispose<int?>((ref) {
  const key = 'trashDays';
  final store = ref.watch(storeProvider);
  final fresh = ref.watch(serverTrashDaysProvider).value;
  if (fresh == null) return int.tryParse(store.getString(key) ?? '');
  if (store.getString(key) != '$fresh') store.setString(key, '$fresh');
  return fresh;
});

/// What's in the trash now, newest first.
final trashPhotosProvider = Provider<List<Photo>>((ref) {
  final gone = ref.watch(trashGoneProvider);
  return (ref.watch(collectionsProvider).value?.trash ?? const <Photo>[]).where((p) => !gone.contains(p.id)).toList();
});
