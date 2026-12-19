import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'phone_db.g.dart';

/// Where a phone photo stands with the backup.
enum BackupState {
  /// Not on the server yet.
  waiting,

  /// Thread sent it.
  uploaded,

  /// The server already had it (sent earlier, or by the official app).
  onServer,

  /// The last try failed; tried again later or with retry.
  failed,

  /// Older than when backup started, with "photos already on the phone" off.
  skipped,
}

/// Every photo and video in the folders being backed up, and where each
/// stands. The phone side of the backup; the copy of the server's library
/// comes in step 9.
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

@DriftDatabase(tables: [PhoneAssets])
class PhoneDb extends _$PhoneDb {
  PhoneDb(super.e);

  /// The database file in the app's private storage.
  PhoneDb.open() : super(driftDatabase(name: 'thread'));

  @override
  int get schemaVersion => 1;

  // The screens and the background backup can both have it open: wait for
  // the other instead of failing with "database is locked".
  @override
  MigrationStrategy get migration => MigrationStrategy(beforeOpen: (_) async {
        await customStatement('PRAGMA busy_timeout = 5000');
        await customStatement('PRAGMA journal_mode = WAL');
      });

  /// Adds photos not seen before; ones already known are left alone.
  Future<void> addNew(List<PhoneAssetsCompanion> rows) => batch((b) => b.insertAll(phoneAssets, rows, mode: InsertMode.insertOrIgnore));

  Future<List<PhoneAsset>> needingChecksum(int limit) =>
      (select(phoneAssets)..where((a) => a.checksum.isNull() & a.state.isInValues([BackupState.waiting, BackupState.failed]))..limit(limit)).get();

  Future<List<PhoneAsset>> toSend(int limit, {required int maxTries, bool videos = true}) => (select(phoneAssets)
        ..where((a) =>
            a.checksum.isNotNull() &
            (videos ? const Constant(true) : a.isVideo.equals(false)) &
            (a.state.equalsValue(BackupState.waiting) | (a.state.equalsValue(BackupState.failed) & a.tries.isSmallerThanValue(maxTries))))
        ..orderBy([(a) => OrderingTerm.desc(a.createdAt)])
        ..limit(limit))
      .get();

  Future<void> setChecksum(String id, String checksum) => (update(phoneAssets)..where((a) => a.id.equals(id))).write(PhoneAssetsCompanion(checksum: Value(checksum)));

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

  /// Failed ones get a fresh start.
  Future<void> retryFailed() => (update(phoneAssets)..where((a) => a.state.equalsValue(BackupState.failed))).write(const PhoneAssetsCompanion(state: Value(BackupState.waiting), tries: Value(0), error: Value(null)));

  /// Photos in folders no longer backed up, and not sent yet, are dropped
  /// (they're added again if the folder is switched back on).
  Future<void> dropFolders(Set<String> keep) =>
      (delete(phoneAssets)..where((a) => a.folderId.isNotIn(keep) & a.state.isInValues([BackupState.waiting, BackupState.failed, BackupState.skipped]))).go();

  /// Counts for the backup screen, kept up to date.
  Stream<BackupCounts> watchCounts() {
    final today = DateTime.now();
    final midnight = DateTime(today.year, today.month, today.day);
    return customSelect(
      '''SELECT
           SUM(state IN (1, 2)) AS done,
           SUM(state != 4) AS total,
           SUM(state = 0 AND is_video = 0) AS next_photos,
           SUM(state = 0 AND is_video = 1) AS next_videos,
           SUM(state = 3) AS failed,
           SUM(state IN (1, 2) AND done_at >= ?) AS today,
           MAX(done_at) AS last
         FROM phone_assets''',
      variables: [Variable(midnight)],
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

  /// The most recent failure reason, for the backup screen.
  Future<String?> lastError() async =>
      (await (select(phoneAssets)..where((a) => a.state.equalsValue(BackupState.failed) & a.error.isNotNull())..limit(1)).getSingleOrNull())?.error;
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
