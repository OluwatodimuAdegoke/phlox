import 'dart:io';

import '../models.dart';
import '../repositories.dart';
import 'sample_graph.dart';

/// Phase 1 only: a few albums made from the sample photos, and the
/// Library's lists. Removed in phase 2.
class SampleCollections implements CollectionsSource {
  static const _albums = [
    ('trails', 'summer trails', 'hills & trails'),
    ('coast', 'by the water', 'the sea'),
    ('home', 'at home', 'home'),
  ];

  @override
  Future<Collections> load(List<Photo> photos, BackupStatus backup) async {
    final byId = {for (final p in photos) p.id: p};
    List<Photo> newestFirst(Iterable<String> ids) => ids.map((id) => byId[id]).whereType<Photo>().toList()..sort((a, b) => b.takenAt.compareTo(a.takenAt));
    final newest = [...photos]..sort((a, b) => b.takenAt.compareTo(a.takenAt));
    return Collections(
      albums: [
        for (final (id, name, group) in _albums) Album(id: id, name: name, photos: newestFirst(SampleGraph.groups[group]!)),
      ],
      videos: const [],
      // The ones still waiting in the sample backup: the newest few.
      phoneOnly: newest.take(backup.total - backup.done).toList(),
      archive: const [],
      trash: newestFirst(['p56.jpg', 'p149.jpg', 'p321.jpg']),
    );
  }

  @override
  Set<String> initialFavorites() => const {'p166.jpg', 'p198.jpg', 'p225.jpg', 'p269.jpg', 'p295.jpg', 'p356.jpg', 'p131.jpg'};

  // Phase 1: nothing to tell; the app keeps track in memory.
  @override
  Future<void> setFavorite(Set<String> ids, bool on) async {}

  @override
  Future<void> restore(Set<String> ids) async {}

  @override
  Future<void> trash(Set<String> ids) async {}

  @override
  Future<void> addToAlbum(String albumId, Set<String> ids) async {}

  @override
  Future<String> createAlbum(String name, Set<String> ids) async => 'new';

  @override
  Future<File?> originalFile(Photo photo) async => null;

  @override
  Future<void> saveToPhone(Photo photo) async {}

  @override
  Future<bool> deleteFromPhone(Photo photo) async => false;

  @override
  Future<void> deleteForGood(Set<String> ids) async {}
}
