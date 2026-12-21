import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/phone_db.dart';
import '../repositories.dart';

/// Copies the server's library into the phone database with Immich's sync
/// stream, the way the Immich app does: the first time everything, after
/// that only what changed. Each batch is acked once stored, so a sync cut
/// off halfway carries on from there next time.
class LibrarySync {
  LibrarySync({required this.db, required this.server, required this.findServer});

  final PhoneDb db;
  final LibraryServer server;

  /// The address to use now, or null when the Pi can't be reached.
  final Future<String?> Function() findServer;

  /// A short line per sync for the phone's log (counts only).
  void Function(String line)? log;

  static const types = ['AssetsV2', 'AssetExifsV1', 'AlbumsV2', 'AlbumToAssetsV1', 'AlbumAssetsV2', 'AlbumAssetExifsV1'];

  Future<bool>? _running;

  /// Syncs once; a call while one runs shares it. True when it finished.
  Future<bool> run() => _running ??= _run().whenComplete(() => _running = null);

  Future<bool> _run() async {
    final address = await findServer();
    if (address == null) return false;
    var reset = false;
    var changes = 0;
    Future<void> onBatch(List<SyncLine> lines) async {
      if (lines.any((l) => l.type == 'SyncResetV1')) reset = true;
      changes += await store(lines);
      final acks = <String, String>{};
      for (final l in lines) {
        acks[l.type] = l.ack;
      }
      await server.syncAck(address, acks.values.toList());
    }

    await server.syncStream(address, types, onBatch);
    if (reset) {
      // The server asked to start over: fetch it all, then drop what didn't
      // come again. The old copy stays on screen meanwhile.
      final seen = Seen();
      _seen = seen;
      try {
        await server.syncStream(address, types, onBatch, reset: true);
      } finally {
        _seen = null;
      }
      await db.keepOnly(assets: seen.assets, albums: seen.albums, items: seen.items);
    }
    log?.call('library sync: $changes changes${reset ? ' (started over)' : ''}');
    return true;
  }

  /// While starting over: what the server sent again.
  Seen? _seen;

  /// Stores a batch of lines; returns how many changed something.
  Future<int> store(List<SyncLine> lines) async {
    final assets = <String, RemoteAssetsCompanion>{};
    final shared = <String, RemoteAssetsCompanion>{};
    final exifs = <String, RemoteExifsCompanion>{};
    final albums = <String, RemoteAlbumsCompanion>{};
    final items = <AlbumItemsCompanion>[];
    final goneAssets = <String>[];
    final goneAlbums = <String>[];
    final goneItems = <(String, String)>[];
    var n = 0;

    // Applied in order, so a delete after an update wins and vice versa.
    Future<void> flush() async {
      final seen = _seen;
      if (seen != null) {
        seen.assets
          ..addAll(assets.keys)
          ..addAll(shared.keys);
        seen.albums.addAll(albums.keys);
        seen.items.addAll([for (final i in items) (i.albumId.value, i.assetId.value)]);
      }
      await db.transaction(() async {
        if (assets.isNotEmpty) await db.putRemote(assets.values.toList());
        if (shared.isNotEmpty) await db.putShared(shared.values.toList());
        if (exifs.isNotEmpty) await db.putExifs(exifs.values.toList());
        if (albums.isNotEmpty) await db.putAlbums(albums.values.toList());
        if (items.isNotEmpty) await db.putAlbumItems(items.toList());
        if (goneAssets.isNotEmpty) await db.dropRemote(goneAssets.toList());
        if (goneAlbums.isNotEmpty) await db.dropAlbums(goneAlbums.toList());
        if (goneItems.isNotEmpty) await db.dropAlbumItems(goneItems.toList());
      });
      assets.clear();
      shared.clear();
      exifs.clear();
      albums.clear();
      items.clear();
      goneAssets.clear();
      goneAlbums.clear();
      goneItems.clear();
    }

    String? lastKind;
    for (final l in lines) {
      final d = l.data;
      final kind = switch (l.type) {
        'AssetV1' || 'AssetV2' => 'put',
        'AssetExifV1' => 'put',
        'AlbumAssetCreateV2' || 'AlbumAssetUpdateV2' || 'AlbumAssetBackfillV2' || 'AlbumAssetCreateV1' || 'AlbumAssetUpdateV1' || 'AlbumAssetBackfillV1' => 'put',
        'AlbumAssetExifCreateV1' || 'AlbumAssetExifUpdateV1' || 'AlbumAssetExifBackfillV1' => 'put',
        'AlbumV1' || 'AlbumV2' => 'put',
        'AlbumToAssetV1' || 'AlbumToAssetBackfillV1' => 'put',
        'AssetDeleteV1' || 'AlbumDeleteV1' || 'AlbumToAssetDeleteV1' => 'drop',
        _ => null,
      };
      if (kind == null) continue;
      // Keep puts and drops in order: flush when switching between them.
      if (lastKind != null && kind != lastKind) await flush();
      lastKind = kind;
      n++;
      switch (l.type) {
        case 'AssetV1' || 'AssetV2':
          final row = assetRow(d);
          if (row == null) {
            // Hidden (a live photo's video part) or not a photo or video.
            if (d['id'] is String) goneAssets.add(d['id'] as String);
          } else {
            // From your own stream: yours, even if it came first via an album.
            assets[row.id.value] = row.copyWith(mine: const Value(true));
          }
        case 'AlbumAssetCreateV2' || 'AlbumAssetUpdateV2' || 'AlbumAssetBackfillV2' || 'AlbumAssetCreateV1' || 'AlbumAssetUpdateV1' || 'AlbumAssetBackfillV1':
          final row = assetRow(d);
          if (row != null) shared[row.id.value] = row;
        case 'AssetExifV1' || 'AlbumAssetExifCreateV1' || 'AlbumAssetExifUpdateV1' || 'AlbumAssetExifBackfillV1':
          final row = exifRow(d);
          if (row != null) exifs[row.assetId.value] = row;
        case 'AlbumV1' || 'AlbumV2':
          if (d['id'] is String) {
            albums[d['id'] as String] = RemoteAlbumsCompanion.insert(
              id: d['id'] as String,
              name: (d['name'] as String?) ?? '',
              coverId: Value(d['thumbnailAssetId'] as String?),
              updatedAt: Value(_date(d['updatedAt'])),
            );
          }
        case 'AlbumToAssetV1' || 'AlbumToAssetBackfillV1':
          if (d['albumId'] is String && d['assetId'] is String) items.add(AlbumItemsCompanion.insert(albumId: d['albumId'] as String, assetId: d['assetId'] as String));
        case 'AssetDeleteV1':
          if (d['assetId'] is String) goneAssets.add(d['assetId'] as String);
        case 'AlbumDeleteV1':
          if (d['albumId'] is String) goneAlbums.add(d['albumId'] as String);
        case 'AlbumToAssetDeleteV1':
          if (d['albumId'] is String && d['assetId'] is String) goneItems.add((d['albumId'] as String, d['assetId'] as String));
      }
    }
    await flush();
    return n;
  }

  /// A server photo or video as a row, or null for ones Phlox doesn't show.
  static RemoteAssetsCompanion? assetRow(Map<String, Object?> d) {
    final id = d['id'];
    final type = d['type'];
    if (id is! String || (type != 'IMAGE' && type != 'VIDEO')) return null;
    final visibility = (d['visibility'] as String?) ?? 'timeline';
    if (visibility == 'hidden') return null;
    final taken = _wallClock(d['localDateTime']) ?? _date(d['fileCreatedAt'])?.toLocal() ?? DateTime(1970);
    return RemoteAssetsCompanion.insert(
      id: id,
      checksum: hexChecksum((d['checksum'] as String?) ?? ''),
      name: (d['originalFileName'] as String?) ?? '',
      takenAt: taken,
      width: Value(_int(d['width'])),
      height: Value(_int(d['height'])),
      isVideo: Value(type == 'VIDEO'),
      durationMs: Value(durationMs(d['duration'])),
      isFavorite: Value(d['isFavorite'] == true),
      visibility: Value(visibility),
      deletedAt: Value(_date(d['deletedAt'])),
    );
  }

  static RemoteExifsCompanion? exifRow(Map<String, Object?> d) {
    final id = d['assetId'];
    if (id is! String) return null;
    return RemoteExifsCompanion.insert(
      assetId: id,
      make: Value(d['make'] as String?),
      model: Value(d['model'] as String?),
      fNumber: Value((d['fNumber'] as num?)?.toDouble()),
      exposure: Value(d['exposureTime'] as String?),
      iso: Value(_int(d['iso'])),
      sizeBytes: Value(_int(d['fileSizeInByte'])),
      latitude: Value((d['latitude'] as num?)?.toDouble()),
      longitude: Value((d['longitude'] as num?)?.toDouble()),
      city: Value(d['city'] as String?),
      country: Value(d['country'] as String?),
      description: Value(d['description'] as String?),
    );
  }

  /// Immich sends checksums as base64; the backup keeps hex.
  static String hexChecksum(String s) {
    if (RegExp(r'^[0-9a-f]{40}$').hasMatch(s)) return s;
    try {
      return base64.decode(s).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    } on FormatException {
      return s;
    }
  }

  /// "0:00:05.123000" (older servers) or milliseconds.
  static int durationMs(Object? v) {
    if (v is num) return v.toInt();
    if (v is! String) return 0;
    final m = RegExp(r'^(\d+):(\d+):(\d+(?:\.\d+)?)$').firstMatch(v);
    if (m == null) return 0;
    return ((int.parse(m[1]!) * 3600 + int.parse(m[2]!) * 60 + double.parse(m[3]!)) * 1000).round();
  }

  static int? _int(Object? v) => v is num ? v.toInt() : null;
  static DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;

  /// Immich's localDateTime is the time on the camera's clock, written as
  /// if it were UTC: kept as that wall-clock time.
  static DateTime? _wallClock(Object? v) {
    final t = _date(v);
    if (t == null) return null;
    final u = t.toUtc();
    return DateTime(u.year, u.month, u.day, u.hour, u.minute, u.second, u.millisecond);
  }
}

/// What a sync from scratch sent: everything else is gone from the server.
class Seen {
  final assets = <String>{};
  final albums = <String>{};
  final items = <(String, String)>{};
}
