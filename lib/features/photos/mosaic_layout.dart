/// Bento mosaic layout for one month section of the Photos grid.
///
/// Tiles sit on a 4-column grid. A collapsed month shows one block (up to 8
/// tiles); if there are more photos, the last tile becomes "+N". An
/// expanded month repeats blocks until every photo has a tile.
library;

class TileSlot {
  const TileSlot(this.col, this.row, this.colSpan, this.rowSpan);

  final int col;
  final int row;
  final int colSpan;
  final int rowSpan;

  TileSlot shifted(int rows) => TileSlot(col, row + rows, colSpan, rowSpan);

  @override
  String toString() => 'TileSlot($col,$row ${colSpan}x$rowSpan)';
}

class MosaicLayout {
  const MosaicLayout({required this.slots, required this.rows, required this.more});

  /// One slot per tile shown, in photo order (newest first).
  final List<TileSlot> slots;

  /// Total grid rows.
  final int rows;

  /// When > 0, the last slot shows "+[more]" instead of a plain photo.
  final int more;

  static const columns = 4;

  // The two full blocks from the design (3 rows each).
  static const _blockA = [
    TileSlot(0, 0, 1, 1), TileSlot(1, 0, 1, 1), TileSlot(2, 0, 1, 2), TileSlot(3, 0, 1, 1),
    TileSlot(0, 1, 2, 2), TileSlot(3, 1, 1, 1), TileSlot(2, 2, 1, 1), TileSlot(3, 2, 1, 1),
  ];
  static const _blockB = [
    TileSlot(0, 0, 1, 2), TileSlot(1, 0, 1, 1), TileSlot(2, 0, 1, 1), TileSlot(3, 0, 1, 2),
    TileSlot(1, 1, 2, 2), TileSlot(0, 2, 1, 1), TileSlot(3, 2, 1, 1),
  ];

  /// Blocks for 1 to 8 photos. Every block fills its rows completely.
  static const Map<int, List<TileSlot>> _small = {
    1: [TileSlot(0, 0, 4, 2)],
    2: [TileSlot(0, 0, 2, 2), TileSlot(2, 0, 2, 2)],
    3: [TileSlot(0, 0, 2, 2), TileSlot(2, 0, 2, 1), TileSlot(2, 1, 2, 1)],
    4: [TileSlot(0, 0, 2, 2), TileSlot(2, 0, 1, 1), TileSlot(3, 0, 1, 1), TileSlot(2, 1, 2, 1)],
    5: [TileSlot(0, 0, 2, 2), TileSlot(2, 0, 1, 1), TileSlot(3, 0, 1, 1), TileSlot(2, 1, 1, 1), TileSlot(3, 1, 1, 1)],
    6: [TileSlot(0, 0, 2, 2), TileSlot(2, 0, 1, 1), TileSlot(3, 0, 1, 1), TileSlot(2, 1, 1, 1), TileSlot(3, 1, 1, 1), TileSlot(0, 2, 4, 1)],
    7: _blockB,
    8: _blockA,
  };

  static int _rowsOf(List<TileSlot> block) =>
      block.fold(0, (m, s) => s.row + s.rowSpan > m ? s.row + s.rowSpan : m);

  /// [variant] alternates the block shape between months so neighboring
  /// months don't look identical.
  static MosaicLayout forMonth(int count, {required bool expanded, int variant = 0}) {
    if (count <= 0) return const MosaicLayout(slots: [], rows: 0, more: 0);
    final preferred = variant.isEven ? _blockA : _blockB;

    if (!expanded) {
      if (count <= preferred.length) {
        final b = _small[count]!;
        return MosaicLayout(slots: b, rows: _rowsOf(b), more: 0);
      }
      return MosaicLayout(slots: preferred, rows: _rowsOf(preferred), more: count - (preferred.length - 1));
    }

    final slots = <TileSlot>[];
    var rows = 0;
    var remaining = count;
    var useA = variant.isEven;
    while (remaining > 0) {
      final block = remaining >= 8 ? (useA ? _blockA : _blockB) : _small[remaining]!;
      slots.addAll(block.map((s) => s.shifted(rows)));
      rows += _rowsOf(block);
      remaining -= block.length;
      useA = !useA;
    }
    return MosaicLayout(slots: slots, rows: rows, more: 0);
  }
}
