import 'package:flutter_test/flutter_test.dart';
import 'package:thread/features/photos/mosaic_layout.dart';

/// Every cell of the grid is covered by exactly one tile.
void expectFilled(MosaicLayout l) {
  final cells = List.generate(l.rows, (_) => List.filled(MosaicLayout.columns, 0));
  for (final s in l.slots) {
    expect(s.col + s.colSpan, lessThanOrEqualTo(MosaicLayout.columns), reason: '$s overflows');
    for (var r = s.row; r < s.row + s.rowSpan; r++) {
      for (var c = s.col; c < s.col + s.colSpan; c++) {
        cells[r][c]++;
      }
    }
  }
  for (var r = 0; r < l.rows; r++) {
    expect(cells[r], everyElement(1), reason: 'row $r: ${cells[r]}');
  }
}

void main() {
  test('collapsed and expanded layouts fill the grid with one tile per photo', () {
    for (var n = 1; n <= 60; n++) {
      for (final variant in [0, 1]) {
        final collapsed = MosaicLayout.forMonth(n, expanded: false, variant: variant);
        expectFilled(collapsed);
        final shown = collapsed.slots.length - (collapsed.more > 0 ? 1 : 0) + collapsed.more;
        expect(shown, n, reason: 'collapsed n=$n accounts for every photo');

        final expanded = MosaicLayout.forMonth(n, expanded: true, variant: variant);
        expectFilled(expanded);
        expect(expanded.slots.length, n);
        expect(expanded.more, 0);
      }
    }
  });

  test('a big month collapses to one block with a +N tile', () {
    final l = MosaicLayout.forMonth(43, expanded: false, variant: 0);
    expect(l.slots.length, 8);
    expect(l.more, 36);
  });

  test('empty month has no tiles', () {
    expect(MosaicLayout.forMonth(0, expanded: false).slots, isEmpty);
  });
}
