import 'package:flutter_test/flutter_test.dart';
import 'package:phlox/core/icons/tabler_icons.dart';
import 'package:phlox/data/graph_models.dart';
import 'package:phlox/features/graph/cluster_icons.dart';

GraphCluster cluster(String label, {String? word, String? icon, String? autoLabel}) =>
    GraphCluster(id: 'c', label: label, word: word, icon: icon, autoLabel: autoLabel, photoIds: const ['a'], hub: Offset.zero, start: DateTime(2026), end: DateTime(2026));

void main() {
  test("every word has one of Tabler's icons", () {
    expect(wordIcons.length, greaterThan(300));
    expect([for (final e in wordIcons.entries) if (!tablerIcons.containsKey(e.value)) e.key], isEmpty);
  });

  test('a cluster gets its own icon, else its word, else a pin or calendar', () {
    expect(autoIconName(cluster('beach · lisbon', word: 'beach')), 'beach');
    expect(autoIconName(cluster('lake trip', word: 'a dog', autoLabel: 'dog')), 'photo', reason: 'words come without "a"');
    expect(autoIconName(cluster('dog · austin')), 'dog', reason: "older helpers: the label's word");
    expect(autoIconName(cluster('lake trip', autoLabel: 'cake · austin')), 'cake');
    expect(autoIconName(cluster('presentation')), 'presentation', reason: 'older helpers: a word with no place');
    expect(autoIconName(cluster('austin')), 'map-pin');
    expect(autoIconName(cluster('dec 2026')), 'calendar');
    expect(autoIconName(cluster('x', word: 'something new')), 'photo');

    expect(ClusterIcon.of(cluster('x', word: 'beach', icon: 'ti:sun')), isA<GlyphIcon>().having((i) => i.code, 'code', tablerIcons['sun']));
    expect(ClusterIcon.of(cluster('x', word: 'beach', icon: 'photo:p1')), isA<PhotoIcon>().having((i) => i.photoId, 'photo', 'p1'));
    expect(ClusterIcon.of(cluster('x', word: 'beach', icon: 'ti:no-such-icon')), isA<GlyphIcon>().having((i) => i.code, 'code', tablerIcons['beach']));
  });
}
