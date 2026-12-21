import 'dart:async';
import 'dart:math' show min;

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'phone_db.g.dart';

/// Where a phone photo stands with the backup.
enum BackupState {
  /// Not on the server yet.
  waiting,

  /// Phlox sent it.
  uploaded,

  /// The server already had it (sent earlier, or by the official app).
  onServer,

  /// The last try failed; tried again later or with retry.
  failed,

  /// Older than when backup started, with "photos already on the phone" off.
  skipped,
}

/// Every photo and video in the folders being backed up, and where each
/// stands. The phone side of the backup; the server's library is copied
/// into the tables below.
class PhoneAssets extends Table {
  /// Android's id for it (MediaStore).
  TextColumn get id => text()();
  TextColumn get folderId => text()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get modifiedAt => dateTime()();
  BoolColumn get isVideo => boolean().withDefault(const Constant(false))();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  IntColumn get sizeBytes => integer().nullable()();

  /// SHA-1 of the file, as hex. What Immich uses to spot duplicates.
  TextColumn get checksum => text().nullable()();
  IntColumn get state => intEnum<BackupState>()();
  TextColumn get remoteId => text().nullable()();
  TextColumn get error => text().nullable()();
  IntColumn get tries => integer().withDefault(const Constant(0))();
  DateTimeColumn get doneAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The server's library, copied from Immich's sync stream: what the grid,
/// viewer and library show. Text only; pictures are fetched when shown.
/// Indexed by checksum: phone photos are matched to it on every reload.
@TableIndex(name: 'remote_checksum', columns: {#checksum})
class RemoteAssets extends Table {
  TextColumn get id => text()();

  /// SHA-1 as hex, like [PhoneAssets.checksum], so the two can be matched.
  TextColumn get checksum => text()();
  TextColumn get name => text()();

  /// When it was taken, in the time zone it was taken in.
  DateTimeColumn get takenAt => dateTime()();
  IntColumn get width => integer().nullable()();
  IntColumn get height => integer().nullable()();
  BoolColumn get isVideo => boolean().withDefault(const Constant(false))();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();

  /// timeline, archive, hidden or locked.
  TextColumn get visibility => text().withDefault(const Constant('timeline'))();

  /// Set while it's in the trash.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// Yours; false for someone else's photo in an album shared with you
  /// (shown in that album only).
  BoolColumn get mine => boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// What the camera recorded, per server photo.
class RemoteExifs extends Table {
  TextColumn get assetId => text()();
  TextColumn get make => text().nullable()();
  TextColumn get model => text().nullable()();
  RealColumn get fNumber => real().nullable()();
  TextColumn get exposure => text().nullable()();
  IntColumn get iso => integer().nullable()();
  IntColumn get sizeBytes => integer().nullable()();
  RealColumn get latitude => real().nullable()();
  RealColumn get longitude => real().nullable()();
  TextColumn get city => text().nullable()();
  TextColumn get country => text().nullable()();
  TextColumn get description => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {assetId};
}

class RemoteAlbums extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get coverId => text().nullable()();
  DateTimeColumn get updatedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class AlbumItems extends Table {
  TextColumn get albumId => text()();
  TextColumn get assetId => text()();

  @override
  Set<Column<Object>> get primaryKey => {albumId, assetId};
}

@DriftDatabase(tables: [PhoneAssets, RemoteAssets, RemoteExifs, RemoteAlbums, AlbumItems])
class PhoneDb extends _$PhoneDb {
  PhoneDb(super.e);

  /// The database file in the app's private storage.
  PhoneDb.open() : super(driftDatabase(name: 'phlox'));

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
      onUpgrade: (m, from, to) async {
        if (from < 2) {
          await m.createTable(remoteAssets);
          await m.createTable(remoteExifs);
          await m.createTable(remoteAlbums);
          await m.createTable(albumItems);
        }
        if (from == 2) await m.addColumn(remoteAssets, remoteAssets.mine);
        if (from < 4) await m.createIndex(remoteChecksum);
      },
      // The screens and the background backup can both have it open: wait
      // for the other instead of failing with "database is locked".
      beforeOpen: (_) async {
        await customStatement('PRAGMA busy_timeout = 5000');
        await customStatement('PRAGMA journal_mode = WAL');
      });

  /// When the newest photo known on the phone was made.
  Future<DateTime?> newestPhone() async {
    final newest = phoneAssets.createdAt.max();
    return (selectOnly(phoneAssets)..addColumns([newest])).map((r) => r.read(newest)).getSingle();
  }

  /// Adds photos not seen before; ones already known are left alone.
  Future<void> addNew(List<PhoneAssetsCompanion> rows) => batch((b) => b.insertAll(phoneAssets, rows, mode: InsertMode.insertOrIgnore));

  /// With [smallFirst], photos before videos (a file's size is only known
  /// once it's read; videos are the big ones). Failed ones only while they
  /// have tries left, so an unreadable or vanished file isn't read again
  /// and again in the same pass.
  Future<List<PhoneAsset>> needingChecksum(int limit, {required int maxTries, bool smallFirst = false}) => (select(phoneAssets)
        ..where((a) => a.checksum.isNull() & (a.state.equalsValue(BackupState.waiting) | (a.state.equalsValue(BackupState.failed) & a.tries.isSmallerThanValue(maxTries))))
        ..orderBy([if (smallFirst) (a) => OrderingTerm.asc(a.isVideo), (a) => OrderingTerm.desc(a.createdAt)])
        ..limit(limit))
      .get();

  /// Newest first, or with [smallFirst] photos then smallest first.
  Future<List<PhoneAsset>> toSend(int limit, {required int maxTries, bool videos = true, bool smallFirst = false}) => (select(phoneAssets)
        ..where((a) =>
            a.checksum.isNotNull() &
            (videos ? const Constant(true) : a.isVideo.equals(false)) &
            (a.state.equalsValue(BackupState.waiting) | (a.state.equalsValue(BackupState.failed) & a.tries.isSmallerThanValue(maxTries))))
        ..orderBy(smallFirst
            ? [(a) => OrderingTerm.asc(a.isVideo), (a) => OrderingTerm.asc(a.sizeBytes), (a) => OrderingTerm.desc(a.createdAt)]
            : [(a) => OrderingTerm.desc(a.createdAt)])
        ..limit(limit))
      .get();

  Future<void> setChecksum(String id, String checksum, {int? sizeBytes}) =>
      (update(phoneAssets)..where((a) => a.id.equals(id))).write(PhoneAssetsCompanion(checksum: Value(checksum), sizeBytes: Value(sizeBytes)));

  /// [giveUp]: no more automatic tries (retry still works).
  Future<void> mark(String id, BackupState state, {String? remoteId, String? error, bool tried = false, bool giveUp = false}) async {
    final now = DateTime.now();
    await customUpdate(
      'UPDATE phone_assets SET state = ?, remote_id = COALESCE(?, remote_id), error = ?, tries = CASE WHEN ? THEN 99 ELSE tries + ? END, done_at = ? WHERE id = ?',
      variables: [
        Variable.withInt(state.index),
        Variable(remoteId),
        Variable(error),
        Variable.withBool(giveUp),
        Variable.withInt(tried ? 1 : 0),
        Variable(state == BackupState.uploaded || state == BackupState.onServer ? now : null),
        Variable.withString(id),
      ],
      updates: {phoneAssets},
    );
  }

  /// With "photos already on the phone" off, those from before [cutoff] are
  /// skipped; with it on ([cutoff] null), skipped ones come back.
  Future<void> applyCutoff(DateTime? cutoff) async {
    if (cutoff == null) {
      await (update(phoneAssets)..where((a) => a.state.equalsValue(BackupState.skipped))).write(const PhoneAssetsCompanion(state: Value(BackupState.waiting)));
    } else {
      await (update(phoneAssets)..where((a) => a.state.equalsValue(BackupState.waiting) & a.createdAt.isSmallerThanValue(cutoff)))
          .write(const PhoneAssetsCompanion(state: Value(BackupState.skipped)));
      await (update(phoneAssets)..where((a) => a.state.equalsValue(BackupState.skipped) & a.createdAt.isBiggerOrEqualValue(cutoff)))
          .write(const PhoneAssetsCompanion(state: Value(BackupState.waiting)));
    }
  }

  /// Whether anything is waiting to go (or due another try).
  Future<bool> hasWork({required int maxTries}) async =>
      (await (select(phoneAssets)
                ..where((a) => a.state.equalsValue(BackupState.waiting) | (a.state.equalsValue(BackupState.failed) & a.tries.isSmallerThanValue(maxTries)))
                ..limit(1))
              .get())
          .isNotEmpty;

  Future<PhoneAsset?> byId(String id) => (select(phoneAssets)..where((a) => a.id.equals(id))).getSingleOrNull();

  /// Back in the queue if it failed; true when it's waiting now.
  Future<bool> retryOne(String id) async {
    await (update(phoneAssets)..where((a) => a.id.equals(id) & a.state.equalsValue(BackupState.failed)))
        .write(const PhoneAssetsCompanion(state: Value(BackupState.waiting), tries: Value(0), error: Value(null)));
    return (await byId(id))?.state == BackupState.waiting;
  }

  /// One photo's backup record, as it changes.
  Stream<PhoneAsset?> watchOne(String id) => (select(phoneAssets)..where((a) => a.id.equals(id))).watchSingleOrNull();

  /// Failed ones get a fresh start.
  Future<void> retryFailed() => (update(phoneAssets)..where((a) => a.state.equalsValue(BackupState.failed))).write(const PhoneAssetsCompanion(state: Value(BackupState.waiting), tries: Value(0), error: Value(null)));

  /// Photos in a folder that weren't found there any more (deleted on the
  /// phone): dropped, so they leave the grid and the backup count. Ones on
  /// the server stay in the grid as the server's.
  Future<void> dropMissing(String folderId, Set<String> seen) async {
    final rows = await (selectOnly(phoneAssets)
          ..addColumns([phoneAssets.id])
          // Backed-up ones too: gone from the phone, they stay on the server
          // (and in the grid as the server's), but leave the backup count.
          ..where(phoneAssets.folderId.equals(folderId)))
        .map((r) => r.read(phoneAssets.id)!)
        .get();
    final gone = [for (final id in rows) if (!seen.contains(id)) id];
    for (var i = 0; i < gone.length; i += 500) {
      await dropPhone(gone.sublist(i, i + 500 > gone.length ? gone.length : i + 500));
    }
  }

  /// Photos in folders no longer backed up, and not sent yet, are dropped
  /// (they're added again if the folder is switched back on).
  /// Videos not backed up yet leave the list (skip videos is on). Ones
  /// already on the server stay.
  Future<void> dropVideos() =>
      (delete(phoneAssets)..where((a) => a.isVideo.equals(true) & a.state.isInValues([BackupState.waiting, BackupState.failed, BackupState.skipped]))).go();

  Future<void> dropFolders(Set<String> keep) =>
      (delete(phoneAssets)..where((a) => a.folderId.isNotIn(keep) & a.state.isInValues([BackupState.waiting, BackupState.failed, BackupState.skipped]))).go();

  /// Counts for the backup screen, kept up to date.
  Stream<BackupCounts> watchCounts() {
    // "Today" is worked out by SQLite on each read (last midnight, local
    // time), so it's right after midnight too.
    return customSelect(
      '''SELECT
           SUM(state IN (1, 2)) AS done,
           SUM(state != 4) AS total,
           SUM(state = 0 AND is_video = 0) AS next_photos,
           SUM(state = 0 AND is_video = 1) AS next_videos,
           SUM(state = 3) AS failed,
           -- Sent today: ones the server already had were only checked.
           SUM(state = 1 AND done_at >= CAST(strftime('%s', 'now', 'localtime', 'start of day', 'utc') AS INTEGER)) AS today,
           MAX(done_at) AS last
         FROM phone_assets''',
      readsFrom: {phoneAssets},
    ).watchSingle().map((r) => BackupCounts(
          done: r.read<int?>('done') ?? 0,
          total: r.read<int?>('total') ?? 0,
          nextPhotos: r.read<int?>('next_photos') ?? 0,
          nextVideos: r.read<int?>('next_videos') ?? 0,
          failed: r.read<int?>('failed') ?? 0,
          doneToday: r.read<int?>('today') ?? 0,
          lastDone: r.readNullable<DateTime>('last'),
        ));
  }

  /// A failure reason, for the backup screen: the newest photo's.
  Future<String?> lastError() async =>
      (await (select(phoneAssets)
                ..where((a) => a.state.equalsValue(BackupState.failed) & a.error.isNotNull())
                ..orderBy([(a) => OrderingTerm.desc(a.createdAt)])
                ..limit(1))
              .getSingleOrNull())
          ?.error;

  // ── The server's library ──

  Future<void> putRemote(List<RemoteAssetsCompanion> rows) => batch((b) => b.insertAllOnConflictUpdate(remoteAssets, rows));
  /// Photos from albums shared with you: added, or updated without
  /// changing whether they're yours.
  Future<void> putShared(List<RemoteAssetsCompanion> rows) => batch((b) {
        for (final r in rows) {
          b.insert(remoteAssets, r.copyWith(mine: const Value(false)), onConflict: DoUpdate((_) => r.copyWith(mine: const Value.absent())));
        }
      });
  Future<void> putExifs(List<RemoteExifsCompanion> rows) => batch((b) => b.insertAllOnConflictUpdate(remoteExifs, rows));
  Future<void> putAlbums(List<RemoteAlbumsCompanion> rows) => batch((b) => b.insertAllOnConflictUpdate(remoteAlbums, rows));
  Future<void> putAlbumItems(List<AlbumItemsCompanion> rows) => batch((b) => b.insertAll(albumItems, rows, mode: InsertMode.insertOrIgnore));

  Future<void> dropRemote(List<String> ids) => batch((b) {
        b.deleteWhere(remoteAssets, (a) => a.id.isIn(ids));
        b.deleteWhere(remoteExifs, (a) => a.assetId.isIn(ids));
        b.deleteWhere(albumItems, (a) => a.assetId.isIn(ids));
      });
  Future<void> dropAlbums(List<String> ids) => batch((b) {
        b.deleteWhere(remoteAlbums, (a) => a.id.isIn(ids));
        b.deleteWhere(albumItems, (a) => a.albumId.isIn(ids));
      });
  Future<void> dropAlbumItems(List<(String album, String asset)> pairs) => batch((b) {
        for (final (album, asset) in pairs) {
          b.deleteWhere(albumItems, (a) => a.albumId.equals(album) & a.assetId.equals(asset));
        }
      });

  /// Another account (or none): forget the library copy, and which phone
  /// photos are on the server, so they're checked again with the new one.
  /// Fingerprints stay: the files haven't changed.
  Future<void> forgetAccount() => transaction(() async {
        await forgetRemote();
        await (update(phoneAssets)..where((a) => a.state.isInValues([BackupState.uploaded, BackupState.onServer, BackupState.failed])))
            .write(const PhoneAssetsCompanion(state: Value(BackupState.waiting), remoteId: Value(null), error: Value(null), tries: Value(0), doneAt: Value(null)));
      });

  /// After syncing from scratch: drops what the server didn't send again.
  Future<void> keepOnly({required Set<String> assets, required Set<String> albums, required Set<(String, String)> items}) async {
    final goneAssets = [for (final a in await allRemote()) if (!assets.contains(a.id)) a.id];
    final goneAlbums = [for (final a in await allAlbums()) if (!albums.contains(a.id)) a.id];
    final goneItems = [for (final i in await allAlbumItems()) if (!items.contains((i.albumId, i.assetId))) (i.albumId, i.assetId)];
    await transaction(() async {
      for (var i = 0; i < goneAssets.length; i += 500) {
        await dropRemote(goneAssets.sublist(i, min(i + 500, goneAssets.length)));
      }
      if (goneAlbums.isNotEmpty) await dropAlbums(goneAlbums);
      if (goneItems.isNotEmpty) await dropAlbumItems(goneItems);
    });
  }

  /// The server told us to start over.
  Future<void> forgetRemote() => batch((b) {
        b.deleteAll(remoteAssets);
        b.deleteAll(remoteExifs);
        b.deleteAll(remoteAlbums);
        b.deleteAll(albumItems);
      });

  Future<List<RemoteAsset>> allRemote() => select(remoteAssets).get();
  Future<List<RemoteExif>> allExifs() => select(remoteExifs).get();
  Future<List<RemoteAlbum>> allAlbums() => (select(remoteAlbums)..orderBy([(a) => OrderingTerm.desc(a.updatedAt)])).get();
  Future<List<AlbumItem>> allAlbumItems() => select(albumItems).get();

  /// Phone photos the server doesn't have (yet), by checksum when known.
  /// Server photos that are also on this phone: server id -> phone id.
  /// Matched by fingerprint, so photos another app backed up count too.
  Future<Map<String, String>> onPhone() async {
    final rows = await customSelect(
      'SELECT r.id AS rid, p.id AS pid FROM phone_assets p JOIN remote_assets r ON r.checksum = p.checksum '
      'UNION SELECT p.remote_id AS rid, p.id AS pid FROM phone_assets p WHERE p.remote_id IS NOT NULL',
      readsFrom: {phoneAssets, remoteAssets},
    ).get();
    return {for (final r in rows) r.read<String>('rid'): r.read<String>('pid')};
  }

  // Sent but not in the library copy yet (until the next sync) counts too,
  // so a photo the background run just sent doesn't vanish.
  static const _phoneOnlyWhere = 'p.state != ? '
      'AND (p.checksum IS NULL OR NOT EXISTS (SELECT 1 FROM remote_assets r WHERE r.checksum = p.checksum OR r.id = p.remote_id))';

  Future<List<PhoneAsset>> phoneOnly() => customSelect(
        'SELECT p.* FROM phone_assets p WHERE $_phoneOnlyWhere',
        variables: [Variable.withInt(BackupState.skipped.index)],
        readsFrom: {phoneAssets, remoteAssets},
      ).asyncMap(phoneAssets.mapFromRow).get();

  Future<void> dropPhone(List<String> ids) => (delete(phoneAssets)..where((a) => a.id.isIn(ids))).go();

  Future<RemoteAsset?> remoteById(String id) => (select(remoteAssets)..where((a) => a.id.equals(id))).getSingleOrNull();

  Future<void> setFavorite(Set<String> ids, bool on) =>
      (update(remoteAssets)..where((a) => a.id.isIn(ids))).write(RemoteAssetsCompanion(isFavorite: Value(on)));
  Future<void> setTrashed(Set<String> ids, DateTime? at) =>
      (update(remoteAssets)..where((a) => a.id.isIn(ids))).write(RemoteAssetsCompanion(deletedAt: Value(at)));

  /// Anything changed in the server's library copy (for refreshing screens).
  /// Fires when what the photo lists show changes (not on the first read):
  /// any change to the server's copy, but on the phone's side only when
  /// the set of phone photos shown changes, not on every backup step.
  Stream<void> watchLibrary() {
    final server = customSelect('SELECT 1', readsFrom: {remoteAssets, remoteAlbums, albumItems}).watch().skip(1);
    final phone = customSelect(
      'SELECT COUNT(*) AS n, TOTAL(p.rowid) AS s, TOTAL(p.rowid * p.rowid) AS q FROM phone_assets p WHERE $_phoneOnlyWhere',
      variables: [Variable.withInt(BackupState.skipped.index)],
      readsFrom: {phoneAssets, remoteAssets},
    ).watchSingle().map((r) => '${r.read<int>('n')} ${r.read<double>('s')} ${r.read<double>('q')}').distinct().skip(1);
    final subs = <StreamSubscription<Object?>>[];
    late final StreamController<void> out;
    out = StreamController<void>(
      onListen: () => subs.addAll([server.listen((_) => out.add(null)), phone.listen((_) => out.add(null))]),
      onCancel: () => Future.wait([for (final s in subs) s.cancel()]),
    );
    return out.stream;
  }

}

class BackupCounts {
  const BackupCounts({this.done = 0, this.total = 0, this.nextPhotos = 0, this.nextVideos = 0, this.failed = 0, this.doneToday = 0, this.lastDone});

  final int done;
  final int total;
  final int nextPhotos;
  final int nextVideos;
  final int failed;
  final int doneToday;
  final DateTime? lastDone;
}
