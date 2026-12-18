import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'graph_models.dart';
import 'models.dart';
import 'repositories.dart';
import 'sample/sample_graph.dart';
import 'sample/sample_library.dart';

/// Swap these two for the real sources in phase 2. Screens only ever read
/// the providers below them.
final photoLibraryProvider = Provider<PhotoLibrary>((ref) => SampleLibrary());
final backupSourceProvider = Provider<BackupSource>((ref) => SampleBackup());
final graphSourceProvider = Provider<GraphSource>((ref) => SampleGraph());

/// Every photo, newest first.
final photosProvider = FutureProvider<List<Photo>>((ref) async {
  final photos = await ref.watch(photoLibraryProvider).loadAll();
  return photos..sort((a, b) => b.takenAt.compareTo(a.takenAt));
});

/// Photos grouped by month, newest month first.
final monthsProvider = FutureProvider<List<MonthGroup>>((ref) async {
  return MonthGroup.group(await ref.watch(photosProvider.future));
});

/// The photo graph, laid out and ready to draw.
final graphProvider = FutureProvider<PhotoGraph>((ref) async {
  final photos = await ref.watch(photosProvider.future);
  return ref.watch(graphSourceProvider).load(photos);
});

final backupStatusProvider = Provider<BackupStatus>((ref) => ref.watch(backupSourceProvider).current());

/// Favorite photo ids. Phase 1 keeps them in memory; phase 2 reads and
/// writes Immich's favorite flag.
class FavoritesNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void toggle(String id) => state = state.contains(id) ? ({...state}..remove(id)) : {...state, id};
}

final favoritesProvider = NotifierProvider<FavoritesNotifier, Set<String>>(FavoritesNotifier.new);
