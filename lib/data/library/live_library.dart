import 'dart:async';

import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:path_provider/path_provider.dart';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../backup/live_backup.dart';
import '../connection.dart';
import '../db/phone_db.dart';
import '../settings/settings.dart';
import '../models.dart';
import '../providers.dart';
import '../repositories.dart';
import 'helper_graph.dart';
import 'images.dart';
import 'library_sync.dart';
import 'video_proxy.dart';

/// True with the real library (main.dart); false in tests and renders.
final liveLibraryProvider = Provider<bool>((ref) => false);

/// The server's library calls, set in main.dart.
final libraryServerProvider = Provider<LibraryServer>((ref) => throw UnimplementedError('set in main.dart'));

/// Pictures fetched from the Pi, set up in main.dart.
final pictureCacheProvider = Provider<PictureCache>((ref) => throw UnimplementedError('set in main.dart'));

Future<String?> _address(Ref ref) => ref.read(connectionProvider.notifier).address();

/// Keeps the phone's copy of the library up to date while Phlox is open:
/// when it opens, when the Pi comes back, when Phlox comes to the front,
/// after the backup sends something, and every 5 minutes.
class LibraryKeeper extends Notifier<bool> {
  late LibrarySync _sync;

  @override
  bool build() {
    _sync = LibrarySync(db: ref.watch(phoneDbProvider), server: ref.watch(libraryServerProvider), findServer: () => _address(ref))
      // ignore: avoid_print
      ..log = (line) => print('PhloxBackup app $line');
    final every = Timer.periodic(const Duration(minutes: 5), (_) => run());
    final life = AppLifecycleListener(onResume: run);
    ref.listen(connectionProvider.select((c) => c.connected), (_, now) {
      if (now) run();
    });
    // Photos just backed up: sync once the backup has gone quiet for a few
    // seconds, not after every file (a big backup would sync constantly).
    Timer? afterBackup;
    ref.listen(backupStatusProvider.select((b) => b.done), (before, now) {
      if (before == null || now <= before) return;
      afterBackup?.cancel();
      afterBackup = Timer(const Duration(seconds: 4), run);
    });
    ref.onDispose(() {
      afterBackup?.cancel();
      every.cancel();
      life.dispose();
    });
    Future.microtask(run);
    return false;
  }

  /// Syncs now; true while one runs.
  Future<void> run() async {
    if (!ref.mounted) return;
    state = true;
    try {
      await _sync.run();
    } on SignedOutException {
      if (ref.mounted) await ref.read(connectionProvider.notifier).look();
    } on Object catch (e) {
      // ignore: avoid_print
      print('PhloxBackup app library sync failed: ${e.runtimeType}');
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

final libraryKeeperProvider = NotifierProvider<LibraryKeeper, bool>(LibraryKeeper.new);

/// Counts up whenever the library copy changes, so the photo lists
/// reload: at once for the first change, then at most every 2 seconds
/// while changes keep coming (a sync or a backup writes many).
Stream<int> libraryChanges(PhoneDb db) {
  late StreamController<int> out;
  StreamSubscription<void>? sub;
  Timer? wait;
  var pending = false;
  var n = 0;
  void emit() => out.add(++n);

  void quiet() {
    wait = Timer(const Duration(seconds: 2), () {
      wait = null;
      if (pending) {
        pending = false;
        emit();
        quiet();
      }
    });
  }

  out = StreamController<int>(
    onListen: () => sub = db.watchLibrary().listen((_) {
      if (wait == null) {
        emit();
        quiet();
      } else {
        pending = true;
      }
    }),
    onCancel: () {
      wait?.cancel();
      return sub?.cancel();
    },
  );
  return out.stream;
}

/// Photos from the database: the server's, plus the phone's not backed up.
class LiveLibrary implements PhotoLibrary {
  LiveLibrary({required this.db, required this.pictures, required this.media});

  final PhoneDb db;
  final PictureCache pictures;
  final PhoneMedia media;

  Map<String, RemoteExif>? _exifs;

  /// Server photos still on the phone (server id -> phone id).
  Map<String, String> _onPhone = const {};

  Photo remotePhoto(RemoteAsset a, RemoteExif? e) => Photo(
        id: a.id,
        image: ServerImage(pictures, a.id, ImageSize.thumbnail, phoneId: _onPhone[a.id], media: media),
        preview: ServerImage(pictures, a.id, ImageSize.preview, phoneId: _onPhone[a.id], media: media),
        width: a.width ?? 1,
        height: a.height ?? 1,
        takenAt: a.takenAt,
        isVideo: a.isVideo,
        durationMs: a.durationMs,
        sizeBytes: e?.sizeBytes,
        camera: e == null || (e.model == null && e.fNumber == null && e.iso == null)
            ? null
            : CameraDetails(model: e.model, fNumber: e.fNumber, exposure: e.exposure, iso: e.iso),
        place: [e?.city, e?.country].whereType<String>().where((s) => s.isNotEmpty).join(', ').toLowerCase().nullIfEmpty,
      );

  Photo phonePhoto(PhoneAsset p) => Photo(
        id: p.id,
        image: PhoneImage(media, p.id),
        preview: PhoneImage(media, p.id, preview: true),
        // Shape unknown until the picture loads; tiles show it square.
        width: 1,
        height: 1,
        takenAt: p.createdAt,
        isVideo: p.isVideo,
        durationMs: p.durationMs,
        sizeBytes: p.sizeBytes,
        backedUp: false,
      );

  Future<(List<RemoteAsset>, Map<String, RemoteExif>)> _remote() async {
    final assets = await db.allRemote();
    final exifs = {for (final e in await db.allExifs()) e.assetId: e};
    _exifs = exifs;
    _onPhone = await db.onPhone();
    return (assets, exifs);
  }

  @override
  Future<List<Photo>> loadAll() async {
    final (assets, exifs) = await _remote();
    return [
      for (final a in assets)
        if (a.mine && a.deletedAt == null && a.visibility == 'timeline') remotePhoto(a, exifs[a.id]),
      for (final p in await db.phoneOnly()) phonePhoto(p),
    ];
  }

  /// Camera details by photo: kept from the last [loadAll], or read now.
  Future<Map<String, RemoteExif>> exifs() async => _exifs ?? (await _remote()).$2;
}

/// Albums, archive, trash and favorites from the database; changes go to
/// the server and then the database.
class LiveCollections implements CollectionsSource {
  LiveCollections({required this.db, required this.library, required this.server, required this.address, PhoneMedia? media, Future<Directory> Function()? downloads})
      : media = media ?? library.media,
        downloads = downloads ?? (() async => Directory.systemTemp.createTemp('originals'));

  final PhoneDb db;
  final LiveLibrary library;
  final LibraryServer server;
  final Future<String?> Function() address;
  final PhoneMedia media;

  /// Where downloaded originals go (the app's cache).
  final Future<Directory> Function() downloads;

  static const originalsLimit = 1000 * 1000 * 1000;

  @override
  Future<Collections> load(List<Photo> photos, {int waiting = 0}) async {
    final assets = await db.allRemote();
    final exifs = await library.exifs();
    final byId = {for (final p in photos) p.id: p};
    // Others' photos in albums shared with you appear only in those albums.
    for (final a in assets) {
      if (!a.mine && a.deletedAt == null) byId.putIfAbsent(a.id, () => library.remotePhoto(a, exifs[a.id]));
    }
    final items = <String, List<Photo>>{};
    for (final i in await db.allAlbumItems()) {
      final p = byId[i.assetId];
      if (p != null) (items[i.albumId] ??= []).add(p);
    }
    List<Photo> newest(Iterable<Photo> ps) => ps.toList()..sort((a, b) => b.takenAt.compareTo(a.takenAt));
    final albums = [
      // Empty ones too: a new album has nothing in it yet.
      for (final a in await db.allAlbums()) Album(id: a.id, name: a.name.toLowerCase(), photos: _coverFirst(newest(items[a.id] ?? const []), a.coverId)),
    ];
    return Collections(
      albums: albums,
      videos: newest(photos.where((p) => p.isVideo && p.backedUp)),
      phoneOnly: newest(photos.where((p) => !p.backedUp)),
      archive: newest([
        for (final a in assets)
          if (a.mine && a.deletedAt == null && a.visibility == 'archive') library.remotePhoto(a, exifs[a.id]),
      ]),
      trash: newest([
        for (final a in assets)
          if (a.mine && a.deletedAt != null) library.remotePhoto(a, exifs[a.id]),
      ]),
      favorites: {
        for (final a in assets)
          if (a.mine && a.isFavorite) a.id,
      },
    );
  }

  static List<Photo> _coverFirst(List<Photo> ps, String? coverId) {
    final i = ps.indexWhere((p) => p.id == coverId);
    if (i <= 0) return ps;
    return [ps[i], ...ps.take(i), ...ps.skip(i + 1)];
  }

  @override
  Set<String> initialFavorites() => const {};

  Future<String> _at() async => await address() ?? (throw StateError("can't reach the server"));

  @override
  Future<void> setFavorite(Set<String> ids, bool on) async {
    final mine = ids.where(isServerId).toSet();
    if (mine.isEmpty) return;
    await server.setFavorite(await _at(), mine, on);
    await db.setFavorite(mine, on);
  }

  @override
  Future<void> restore(Set<String> ids) async {
    await server.restore(await _at(), ids);
    await db.setTrashed(ids, null);
  }

  @override
  Future<void> deleteForGood(Set<String> ids) async {
    await server.deleteForGood(await _at(), ids);
    await db.dropRemote(ids.toList());
  }

  @override
  Future<void> trash(Set<String> ids) async {
    final mine = ids.where(isServerId).toSet();
    if (mine.isEmpty) return;
    await server.trash(await _at(), mine);
    await db.setTrashed(mine, DateTime.now());
  }

  @override
  Future<void> addToAlbum(String albumId, Set<String> ids) async {
    final mine = ids.where(isServerId).toSet();
    if (mine.isEmpty) return;
    await server.addToAlbum(await _at(), albumId, mine);
    await db.putAlbumItems([for (final id in mine) AlbumItemsCompanion.insert(albumId: albumId, assetId: id)]);
  }

  @override
  Future<String> createAlbum(String name, Set<String> ids) async {
    final mine = ids.where(isServerId).toSet();
    final id = await server.createAlbum(await _at(), name, mine);
    await db.putAlbums([RemoteAlbumsCompanion.insert(id: id, name: name, coverId: Value(mine.firstOrNull), updatedAt: Value(DateTime.now()))]);
    if (mine.isNotEmpty) await db.putAlbumItems([for (final a in mine) AlbumItemsCompanion.insert(albumId: id, assetId: a)]);
    return id;
  }

  @override
  Future<File?> originalFile(Photo photo) async {
    if (!photo.backedUp) {
      final path = await media.pathOf(photo.id);
      return path == null ? null : File(path);
    }
    // Still on the phone (the same file, by its fingerprint): no download,
    // and it works with the Pi out of reach.
    if ((await db.onPhone())[photo.id] case final phoneId?) {
      final path = await media.pathOf(phoneId);
      if (path != null && await File(path).exists()) return File(path);
    }
    final row = isServerId(photo.id) ? await db.remoteById(photo.id) : null;
    if (row == null) return null;
    final dir = await downloads();
    final safe = row.name.replaceAll(RegExp(r'[^\w.\- ]'), '_');
    final file = File('${dir.path}/${photo.id}_$safe');
    if (await file.exists() && await file.length() > 0) return file;
    // Kept only for a day, and at most 1 GB: long enough for the app it
    // was shared to to read it.
    await trimFolder(dir, maxBytes: originalsLimit, maxAge: const Duration(days: 1));
    await server.original(await _at(), photo.id, file);
    return file;
  }

  @override
  Future<String?> phoneCopy(Photo photo) async => photo.backedUp ? (await db.onPhone())[photo.id] : photo.id;

  @override
  Future<void> saveToPhone(Photo photo) async {
    final file = await originalFile(photo);
    if (file == null) throw StateError('no file');
    final name = file.path.split('/').last.replaceFirst(RegExp(r'^[0-9a-f-]{36}_'), '');
    await media.saveToGallery(file, name, isVideo: photo.isVideo);
  }

  @override
  Future<Set<String>> withPhoneCopy(List<Photo> photos) async {
    final onPhone = await db.onPhone();
    return {for (final p in photos) if (!p.backedUp || onPhone.containsKey(p.id)) p.id};
  }

  @override
  Future<int> trashPhoneCopies(List<Photo> photos) async {
    final onPhone = await db.onPhone();
    final ids = {for (final p in photos) ?(p.backedUp ? onPhone[p.id] : p.id)}.toList();
    if (ids.isEmpty) return 0;
    final gone = await media.trash(ids);
    if (gone.isNotEmpty) await db.dropPhone(gone);
    return gone.length;
  }

  @override
  Future<bool> deleteFromPhone(Photo photo) async {
    if (photo.backedUp) return false;
    final gone = await media.delete([photo.id]);
    if (gone.isEmpty) return false;
    await db.dropPhone(gone);
    return true;
  }
}

/// Immich's smart search, matched to the photos Phlox shows.
class LiveSearch implements SearchSource {
  LiveSearch({required this.server, required this.address});

  final LibraryServer server;
  final Future<String?> Function() address;

  @override
  Future<List<Photo>> search(String query, SearchFilters filters, List<Photo> photos) async {
    final q = query.trim();
    // No words, a place picked: everything from there, newest first.
    if (q.isEmpty) {
      if (filters.place == null) return const [];
      final now = DateTime.now();
      return photos.where((p) => filters.keeps(p, now) && filters.keepsType(p)).toList()..sort((a, b) => b.takenAt.compareTo(a.takenAt));
    }
    final at = await address();
    if (at == null) throw StateError("can't reach the server");
    final byId = {for (final p in photos) p.id: p};
    final now = DateTime.now();
    Future<List<String>> ids(bool videos) => server.smartSearch(at, q, videos: videos);
    final found = switch (filters.type) {
      SearchType.photos => await ids(false),
      SearchType.videos => await ids(true),
      SearchType.all => [...await ids(false), ...await ids(true)],
    };
    return [
      for (final id in found)
        if (byId[id] case final p? when filters.keeps(p, now)) p,
    ];
  }
}

/// Originals downloaded to share or save, in the app's cache.
Future<Directory> originalsFolder() async => Directory('${(await getApplicationCacheDirectory()).path}/originals').create(recursive: true);

/// The live library's providers, for main.dart.
List<Override> liveLibraryOverrides({required PhoneDb db, required LibraryServer server, required PictureCache pictures, required PhoneMedia media, required VideoProxy videos, required HelperGraph Function(Future<String?> Function() address, int Function() port) graph}) {
  final library = LiveLibrary(db: db, pictures: pictures, media: media);
  return [
    helperGraphProvider.overrideWith((ref) => graph(() => _address(ref), () => ref.read(settingsProvider).helperPort)),
    graphSourceProvider.overrideWith((ref) => ref.watch(helperGraphProvider)!),
    helperRunningProvider.overrideWith((ref) => ref.watch(helperGraphProvider)!.running()),
    liveLibraryProvider.overrideWithValue(true),
    forgetAccountProvider.overrideWith((ref) => () async {
          await db.forgetAccount();
          await pictures.clear();
          await (await originalsFolder()).delete(recursive: true);
          await ref.read(helperGraphProvider)?.forget();
          ref.invalidate(graphProvider);
        }),
    libraryServerProvider.overrideWithValue(server),
    pictureCacheProvider.overrideWithValue(pictures),
    // Pictures and downloaded originals together.
    pictureStorageProvider.overrideWithValue((
      usage: () async => await pictures.usage() + await folderSize(await originalsFolder()),
      clear: () async {
        await pictures.clear();
        await (await originalsFolder()).delete(recursive: true);
      },
      limit: pictures.maxBytes + LiveCollections.originalsLimit,
    )),
    photoLibraryProvider.overrideWithValue(library),
    libraryVersionProvider.overrideWith((ref) => libraryChanges(db)),
    collectionsSourceProvider.overrideWith((ref) => LiveCollections(
          db: db,
          library: library,
          server: server,
          address: () => _address(ref),
          downloads: originalsFolder,
        )),
    searchSourceProvider.overrideWith((ref) => LiveSearch(server: server, address: () => _address(ref))),
    videoSourceProvider.overrideWith((ref) => (video) async {
          // The phone's own copy when it has one (also once backed up):
          // instant, and no network.
          final phoneId = video.backedUp ? (await db.onPhone())[video.id] : video.id;
          final path = phoneId == null ? null : await media.pathOf(phoneId);
          if (path != null && File(path).existsSync()) return (uri: Uri.file(path), headers: const <String, String>{}, isFile: true);
          if (!video.backedUp) return null;
          final at = await _address(ref);
          if (at == null) return null;
          final (uri, headers) = await server.video(at, video.id);
          // Through Phlox: the player gets a local address, never the login.
          return (uri: await videos.serve(uri, headers), headers: const <String, String>{}, isFile: false);
        }),
  ];
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}
