import '../models.dart';
import '../repositories.dart';
import 'sample_graph.dart';

/// Phase 1 only: matches words in the description against the sample
/// groups, standing in for Immich's smart search. Removed in phase 2.
class SampleSearch implements SearchSource {
  SampleSearch({this.now});

  /// Fixed in tests; the real clock otherwise.
  final DateTime? now;

  static const _words = {
    'the sea': ['sea', 'water', 'ocean', 'beach', 'coast', 'wave', 'waves', 'sunset', 'lake', 'boat'],
    'hills & trails': ['hill', 'hills', 'mountain', 'mountains', 'trail', 'trails', 'hike', 'forest', 'tree', 'trees', 'road', 'walk'],
    'fields': ['field', 'fields', 'grass', 'flower', 'flowers', 'farm', 'meadow', 'green', 'nature'],
    'city': ['city', 'street', 'building', 'buildings', 'night', 'urban', 'town', 'bridge'],
    'desk': ['desk', 'laptop', 'work', 'coffee', 'book', 'books', 'office', 'phone'],
    'home': ['home', 'room', 'kitchen', 'interior', 'house', 'family', 'food'],
    'textures': ['texture', 'textures', 'pattern', 'wall', 'close', 'closeup', 'detail', 'abstract'],
  };

  @override
  Future<List<Photo>> search(String query, SearchFilters filters, List<Photo> photos) async {
    if (filters.type == SearchType.videos) return const [];
    final words = query.toLowerCase().split(RegExp(r'[^a-z]+')).where((w) => w.isNotEmpty).toSet();
    final now = this.now ?? DateTime.now();
    final byId = {for (final p in photos) p.id: p};
    // Groups ranked by how many of the words they match.
    final scored = [
      for (final e in _words.entries)
        (e.key, e.value.where(words.contains).length + (words.contains(e.key) ? 1 : 0)),
    ].where((s) => s.$2 > 0).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
    final seen = <String>{};
    final results = <Photo>[];
    for (final (group, _) in scored) {
      for (final id in SampleGraph.groups[group]!) {
        final p = byId[id];
        if (p != null && filters.keeps(p, now) && seen.add(id)) results.add(p);
      }
    }
    return results;
  }
}
