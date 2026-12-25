import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/painting.dart' show AssetImage;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:phlox/data/db/phone_db.dart';
import 'package:phlox/data/immich/immich_server.dart';
import 'package:phlox/data/immich/session_store.dart';
import 'package:phlox/data/library/images.dart';
import 'package:phlox/data/library/library_sync.dart';
import 'package:phlox/data/library/live_library.dart';
import 'package:phlox/data/models.dart';
import 'package:phlox/data/repositories.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phlox/data/providers.dart';
import 'package:phlox/data/sample/sample_library.dart';
import 'package:phlox/data/connection.dart';
import 'package:phlox/data/settings/settings.dart';

const _a = '11111111-1111-4111-8111-111111111111';
const _b = '22222222-2222-4222-8222-222222222222';
const _hidden = '33333333-3333-4333-8333-333333333333';
const _album = '44444444-4444-4444-8444-444444444444';

// SHA-1 of "x" as base64 and hex.
const _b64 = 'EVtDJ2l/IiBkj8l7Sm5jtyIZPFs=';
const _hex = '115b4327697f2220648fc97b4a6e63b722193c5b';

Map<String, Object?> asset(String id, {String type = 'IMAGE', String visibility = 'timeline', String? deletedAt, bool fav = false, String checksum = _b64}) => {
      'id': id,
      'checksum': checksum,
      'originalFileName': 'IMG_$id.jpg',
      'fileCreatedAt': '2026-12-01T10:00:00.000Z',
      'localDateTime': '2026-12-01T04:00:00.000Z',
      'type': type,
      'visibility': visibility,
      'deletedAt': deletedAt,
      'isFavorite': fav,
      'duration': type == 'VIDEO' ? '0:00:05.500000' : null,
      'width': 4000,
      'height': 3000,
    };

/// A server that answers the sync stream with [lines] and records acks.
class FakeLibrary implements LibraryServer {
  FakeLibrary(this.lines);

  List<SyncLine> lines;

  /// What a sync from scratch sends.
  List<SyncLine> resetLines = const [];
  final acks = <String>[];
  final favorites = <String, bool>{};

  @override
  Future<void> syncStream(String address, List<String> types, Future<void> Function(List<SyncLine> lines) onBatch, {bool reset = false}) async {
    final send = reset ? resetLines : lines;
    if (send.isNotEmpty) await onBatch(send);
  }

  @override
  Future<void> syncAck(String address, List<String> acks) async => this.acks.addAll(acks);

  @override
  Future<void> syncForget(String address) async {}

  @override
  Future<List<int>?> image(String address, String id, ImageSize size) async => null;

  @override
  Future<(Uri, Map<String, String>)> video(String address, String id) async => (Uri.parse('http://x/$id'), const <String, String>{});

  @override
  Future<void> setFavorite(String address, Set<String> ids, bool on) async {
    for (final id in ids) {
      favorites[id] = on;
    }
  }

  @override
  Future<void> restore(String address, Set<String> ids) async {}

  @override
  Future<void> deleteForGood(String address, Set<String> ids) async {}

  @override
  Future<List<String>> smartSearch(String address, String query, {bool videos = false}) async => [_b, 'not-here', _a];

  final trashed = <String>{};
  final added = <String, Set<String>>{};

  @override
  Future<void> trash(String address, Set<String> ids) async => trashed.addAll(ids);

  @override
  Future<void> addToAlbum(String address, String albumId, Set<String> ids) async => (added[albumId] ??= {}).addAll(ids);

  @override
  Future<String> createAlbum(String address, String name, Set<String> ids) async {
    added['new-$name'] = {...ids};
    return 'new-$name';
  }

  @override
  Future<void> original(String address, String id, File to) => to.writeAsString('original of $id');

}

SyncLine line(String type, Map<String, Object?> data, String ack) => (type: type, data: data, ack: ack);

void main() {
  late PhoneDb db;
  setUp(() => db = PhoneDb(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('checksums and durations are read the way the backup keeps them', () {
    expect(LibrarySync.hexChecksum(_b64), _hex);
    expect(LibrarySync.hexChecksum(_hex), _hex);
    expect(LibrarySync.durationMs('0:01:05.500000'), 65500);
    expect(LibrarySync.durationMs(4200), 4200);
    expect(LibrarySync.durationMs(null), 0);
  });

  test('a sync stores photos, albums and deletes, and acks the last of each kind', () async {
    final server = FakeLibrary([
      line('AssetV2', asset(_a, fav: true), 'a1'),
      line('AssetV2', asset(_b, type: 'VIDEO'), 'a2'),
      line('AssetV2', asset(_hidden, visibility: 'hidden'), 'a3'),
      line('AssetExifV1', {'assetId': _a, 'model': 'SM-S906U', 'fNumber': 1.8, 'exposureTime': '1/120', 'iso': 50, 'fileSizeInByte': 4200000, 'city': 'Austin', 'country': 'United States'}, 'e1'),
      line('AlbumV2', {'id': _album, 'name': 'Summer', 'thumbnailAssetId': _b, 'updatedAt': '2026-12-02T00:00:00.000Z'}, 'al1'),
      line('AlbumToAssetV1', {'albumId': _album, 'assetId': _a}, 'aa1'),
      line('AlbumToAssetV1', {'albumId': _album, 'assetId': _b}, 'aa2'),
      line('SyncCompleteV1', const {}, 'done'),
    ]);
    final sync = LibrarySync(db: db, server: server, findServer: () async => 'http://192.168.1.20:2283');
    expect(await sync.run(), isTrue);
    expect(server.acks.toSet(), {'a3', 'e1', 'al1', 'aa2', 'done'});

    final all = {for (final a in await db.allRemote()) a.id: a};
    expect(all.keys.toSet(), {_a, _b});
    expect(all[_a]!.checksum, _hex);
    expect(all[_a]!.takenAt, DateTime(2026, 12, 1, 4));
    expect(all[_a]!.isFavorite, isTrue);
    expect(all[_b]!.isVideo, isTrue);
    expect(all[_b]!.durationMs, 5500);

    // Then the server deletes one and takes it out of the album.
    server.lines = [
      line('AlbumToAssetDeleteV1', {'albumId': _album, 'assetId': _b}, 'aa3'),
      line('AssetDeleteV1', {'assetId': _b}, 'd1'),
    ];
    await sync.run();
    expect((await db.allRemote()).map((a) => a.id), [_a]);
    expect((await db.allAlbumItems()).map((i) => i.assetId), [_a]);
  });

  test('the library shows server photos and phone photos not backed up, not both', () async {
    await LibrarySync(db: db, server: FakeLibrary([
      line('AssetV2', asset(_a), 'a1'),
      line('AssetV2', asset(_b, deletedAt: '2026-12-03T00:00:00.000Z'), 'a2'),
      line('AssetExifV1', {'assetId': _a, 'model': 'SM-S906U', 'city': 'Austin', 'country': 'United States'}, 'e1'),
    ]), findServer: () async => 'x').run();
    PhoneAssetsCompanion phone(String id, BackupState state, String? checksum, {String? remoteId}) => PhoneAssetsCompanion.insert(
          id: id,
          folderId: 'cam',
          name: '$id.jpg',
          createdAt: DateTime(2026, 12, 5),
          modifiedAt: DateTime(2026, 12, 5),
          state: state,
          checksum: Value(checksum),
          remoteId: Value(remoteId),
        );
    await db.addNew([
      phone('1', BackupState.waiting, null), // not checked yet: shown
      phone('2', BackupState.waiting, _hex), // the server has it: hidden
      phone('3', BackupState.uploaded, 'ff'), // sent, not in the library copy yet: shown
      phone('6', BackupState.uploaded, 'dd', remoteId: _b), // sent, and in the library copy: hidden
      phone('4', BackupState.skipped, null), // older than backup: hidden
      phone('5', BackupState.failed, 'ee'), // failed: shown
    ]);
    final pictures = PictureCache(server: FakeLibrary(const []), findServer: () async => 'x', dir: () async => throw UnimplementedError());
    final library = LiveLibrary(db: db, pictures: pictures, media: SampleMedia());
    final photos = await library.loadAll();
    expect(photos.map((p) => p.id).toSet(), {_a, '1', '3', '5'});
    final a = photos.firstWhere((p) => p.id == _a);
    expect(a.backedUp, isTrue);
    expect(a.place, 'austin, united states');
    expect(a.camera?.model, 'SM-S906U');
    // Still on the phone (same fingerprint): its picture comes from the phone.
    expect((a.image as ServerImage).phoneId, '2');
    expect((a.preview! as ServerImage).phoneId, '2');
    expect(photos.firstWhere((p) => p.id == '1').backedUp, isFalse);

    final server = FakeLibrary(const []);
    final collections = LiveCollections(db: db, library: library, server: server, address: () async => 'x');
    final c = await collections.load(photos);
    expect(c.trash.map((p) => p.id), [_b]);
    expect(c.phoneOnly.map((p) => p.id).toSet(), {'1', '3', '5'});

    // Favorites go to the server, and only for server photos.
    await collections.setFavorite({_a, '1'}, true);
    expect(server.favorites, {_a: true});
    expect((await db.allRemote()).firstWhere((r) => r.id == _a).isFavorite, isTrue);

    // Smart search keeps the server's order and drops what Phlox doesn't show.
    final found = await LiveSearch(server: server, address: () async => 'x').search('dog', const SearchFilters(), photos);
    expect(found.map((p) => p.id), [_a]);
  });

  test('the sync stream is read line by line, across chunks', () async {
    final store = MemorySessionStore();
    await store.write(const Session(token: 't', email: 'me@x'));
    final client = MockClient.streaming((req, _) async {
      expect(req.url.path, '/api/sync/stream');
      expect(req.headers['authorization'], 'Bearer t');
      final text = '${jsonEncode({'type': 'AssetV2', 'data': asset(_a), 'ack': 'a1'})}\n${jsonEncode({'type': 'SyncCompleteV1', 'data': {}, 'ack': 'done'})}\n';
      final bytes = utf8.encode(text);
      return http.StreamedResponse(Stream.fromIterable([bytes.sublist(0, 50), bytes.sublist(50)]), 200);
    });
    final got = <SyncLine>[];
    await ImmichServer(sessions: store, allowed: allowAll, client: client).syncStream('http://192.168.1.20:2283', LibrarySync.types, (l) async => got.addAll(l));
    expect(got.map((l) => l.ack), ['a1', 'done']);
    expect(got.first.data['id'], _a);

    final ended = MockClient.streaming((req, _) async => http.StreamedResponse(const Stream.empty(), 401));
    expect(() => ImmichServer(sessions: store, allowed: allowAll, client: ended).syncStream('http://192.168.1.20:2283', LibrarySync.types, (_) async {}), throwsA(isA<SignedOutException>()));
  });

  test('recent searches start empty with the real library and are kept', () {
    final store = MemoryStore({});
    ProviderContainer make() => ProviderContainer(overrides: [
          storeProvider.overrideWithValue(store),
          photoLibraryProvider.overrideWithValue(LiveLibrary(db: db, pictures: PictureCache(server: FakeLibrary(const []), findServer: () async => 'x', dir: () async => throw UnimplementedError()), media: SampleMedia())),
        ]);
    final first = make();
    expect(first.read(recentSearchesProvider), isEmpty);
    first.read(recentSearchesProvider.notifier).add('dog');
    first.read(recentSearchesProvider.notifier).add('beach');
    first.dispose();
    final again = make();
    expect(again.read(recentSearchesProvider), ['beach', 'dog']);
    again.read(recentSearchesProvider.notifier).clear();
    again.dispose();
    final cleared = make();
    expect(cleared.read(recentSearchesProvider), isEmpty);
    cleared.dispose();
  });

  test('photo actions: trash, albums, originals, and shared albums', () async {
    final server = FakeLibrary([
      line('AssetV2', asset(_a), 'a1'),
      line('AlbumV2', {'id': _album, 'name': 'Shared trip', 'updatedAt': '2026-12-02T00:00:00.000Z'}, 'al1'),
      // Someone else's photo in an album shared with you.
      line('AlbumAssetCreateV2', asset(_b), 'aa1'),
      line('AlbumToAssetV1', {'albumId': _album, 'assetId': _b}, 'at1'),
      // Your own photo arriving through the album too stays yours.
      line('AlbumAssetCreateV2', asset(_a), 'aa2'),
    ]);
    await LibrarySync(db: db, server: server, findServer: () async => 'x').run();
    final rows = {for (final r in await db.allRemote()) r.id: r};
    expect(rows[_a]!.mine, isTrue);
    expect(rows[_b]!.mine, isFalse);

    final pictures = PictureCache(server: server, findServer: () async => 'x', dir: () async => throw UnimplementedError());
    final library = LiveLibrary(db: db, pictures: pictures, media: SampleMedia());
    final photos = await library.loadAll();
    expect(photos.map((p) => p.id), [_a], reason: "others' photos stay out of your timeline");
    final dir = await Directory.systemTemp.createTemp('originals');
    final collections = LiveCollections(db: db, library: library, server: server, address: () async => 'x', downloads: () async => dir);
    final c = await collections.load(photos);
    expect(c.albums.single.photos.map((p) => p.id), [_b], reason: 'but show in the shared album');

    final file = await collections.originalFile(photos.single);
    expect(await file!.readAsString(), 'original of $_a');

    await collections.addToAlbum(_album, {_a, '1'});
    expect(server.added[_album], {_a});
    final made = await collections.createAlbum('dogs', {_a});
    expect((await db.allAlbums()).map((a) => a.id), contains(made));

    await collections.trash({_a});
    expect(server.trashed, {_a});
    expect((await library.loadAll()), isEmpty);
    await dir.delete(recursive: true);
  });

  test('search by place, with or without words', () async {
    final photos = [
      Photo(id: 'p1', image: const AssetImage('x'), width: 1, height: 1, takenAt: DateTime(2026, 1, 1), place: 'austin, united states'),
      Photo(id: 'p2', image: const AssetImage('x'), width: 1, height: 1, takenAt: DateTime(2026, 2, 1), place: 'lisbon, portugal'),
      Photo(id: 'p3', image: const AssetImage('x'), width: 1, height: 1, takenAt: DateTime(2026, 3, 1), place: 'austin, united states'),
    ];
    final search = LiveSearch(server: FakeLibrary(const []), address: () async => 'x');
    const austin = SearchFilters(place: 'austin, united states');
    expect((await search.search('', austin, photos)).map((p) => p.id), ['p3', 'p1']);
    expect(await search.search('', const SearchFilters(), photos), isEmpty);
  });

  PhoneAssetsCompanion row(String id, BackupState state, {String folder = 'cam'}) => PhoneAssetsCompanion.insert(
        id: id,
        folderId: folder,
        name: '$id.jpg',
        createdAt: DateTime(2026, 12, 5),
        modifiedAt: DateTime(2026, 12, 5),
        state: state,
        checksum: const Value('ab'),
      );

  test('another account: the library copy is forgotten and every photo is checked again', () async {
    await LibrarySync(db: db, server: FakeLibrary([line('AssetV2', asset(_a), 'a1')]), findServer: () async => 'x').run();
    await db.addNew([row('1', BackupState.uploaded), row('2', BackupState.onServer), row('3', BackupState.skipped), row('4', BackupState.waiting)]);
    await db.mark('1', BackupState.uploaded, remoteId: _a);
    await db.forgetAccount();
    expect(await db.allRemote(), isEmpty);
    final states = {for (final p in await (db.select(db.phoneAssets)).get()) p.id: (p.state, p.remoteId, p.checksum)};
    expect(states, {
      '1': (BackupState.waiting, null, 'ab'),
      '2': (BackupState.waiting, null, 'ab'),
      '3': (BackupState.skipped, null, 'ab'),
      '4': (BackupState.waiting, null, 'ab'),
    });
  });

  test('switching account forgets only when the account changes', () async {
    var forgot = 0;
    var account = 'u-1';
    final container = ProviderContainer(overrides: [
      storeProvider.overrideWithValue(MemoryStore()),
      serverSourceProvider.overrideWithValue(_Accounts(() => account)),
      forgetAccountProvider.overrideWithValue(() async => forgot++),
    ]);
    addTearDown(container.dispose);
    Future<void> signIn() => switchAccount(container.read);
    await signIn();
    expect((forgot, container.read(settingsProvider).account), (0, 'u-1'), reason: 'first sign-in: nothing to forget');
    await signIn();
    expect(forgot, 0, reason: 'same account again');
    // Saved by the earlier version, with the address: still the same account.
    container.read(settingsProvider.notifier).update((s) => s.copyWith(account: '100.100.1.20|u-1'));
    await signIn();
    expect((forgot, container.read(settingsProvider).account), (0, 'u-1'));
    account = 'u-2';
    await signIn();
    expect((forgot, container.read(settingsProvider).account), (1, 'u-2'));
  });

  test('photos deleted on the phone leave, backed-up ones too (the server keeps them)', () async {
    await db.addNew([row('1', BackupState.waiting), row('2', BackupState.failed), row('3', BackupState.uploaded), row('4', BackupState.waiting, folder: 'other')]);
    await db.dropMissing('cam', {'2'});
    expect({for (final p in await db.select(db.phoneAssets).get()) p.id}, {'2', '4'});
  });

  test('starting over keeps the old copy until the new one is in, then drops what is gone', () async {
    final server = FakeLibrary([
      line('AssetV2', asset(_a), 'a1'),
      line('AssetV2', asset(_b), 'a2'),
      line('AlbumV2', {'id': _album, 'name': 'Summer'}, 'al1'),
      line('AlbumToAssetV1', {'albumId': _album, 'assetId': _b}, 'aa1'),
    ]);
    final sync = LibrarySync(db: db, server: server, findServer: () async => 'x');
    await sync.run();
    var during = <String>{};
    server
      ..lines = [line('SyncResetV1', const {}, 'r')]
      ..resetLines = [line('AssetV2', asset(_a), 'a3')];
    // Mid-reset the old photos are still there.
    db.watchLibrary().listen((_) async => during = {for (final a in await db.allRemote()) a.id});
    await sync.run();
    expect(during, contains(_b));
    expect((await db.allRemote()).map((a) => a.id), [_a]);
    expect(await db.allAlbums(), isEmpty);
    expect(await db.allAlbumItems(), isEmpty);
  });

  test('the library reloads when the phone photos shown change, not on every backup step', () async {
    await db.addNew([row('1', BackupState.waiting)]);
    var fired = 0;
    final sub = db.watchLibrary().listen((_) => fired++);
    await pumpEventQueue();
    await db.setChecksum('1', 'abc', sizeBytes: 10);
    await db.mark('1', BackupState.uploaded, remoteId: 'r1');
    await pumpEventQueue();
    expect(fired, 0, reason: 'still shown as a phone photo');
    await db.addNew([row('2', BackupState.waiting)]);
    await pumpEventQueue();
    expect(fired, 1);
    await sub.cancel();
  });

  test('a picture fetched from the Pi reaches everyone who asked, then comes from the phone', () async {
    final server = _Pictures();
    final dir = await Directory.systemTemp.createTemp('pictures');
    addTearDown(() => dir.delete(recursive: true));
    final pictures = PictureCache(server: server, findServer: () async => 'x', dir: () async => dir);
    // Asked twice at once (two tiles): fetched once, and both get it.
    final both = await Future.wait([pictures.load(_a, ImageSize.thumbnail), pictures.load(_a, ImageSize.thumbnail)]).timeout(const Duration(seconds: 2));
    expect(both, [
      [1, 2, 3],
      [1, 2, 3],
    ]);
    expect(server.asked, 1);
    // Asked again: from the copy kept on the phone.
    expect(await pictures.load(_a, ImageSize.thumbnail).timeout(const Duration(seconds: 2)), [1, 2, 3]);
    expect(server.asked, 1);
  });

  test("a backed-up photo still on the phone is shared from the phone's file, not downloaded", () async {
    await LibrarySync(db: db, server: FakeLibrary([line('AssetV2', asset(_a), 'a1')]), findServer: () async => 'x').run();
    await db.addNew([
      PhoneAssetsCompanion.insert(id: '2', folderId: 'cam', name: '2.jpg', createdAt: DateTime(2026, 12, 5), modifiedAt: DateTime(2026, 12, 5), state: BackupState.onServer, checksum: const Value(_hex)),
    ]);
    final dir = await Directory.systemTemp.createTemp('phone');
    addTearDown(() => dir.delete(recursive: true));
    final mine = await File('${dir.path}/2.jpg').writeAsString('the phone copy');
    final media = _MediaAt({'2': mine.path});
    final server = FakeLibrary(const []);
    final library = LiveLibrary(db: db, pictures: PictureCache(server: server, findServer: () async => 'x', dir: () async => dir), media: media);
    final photos = await library.loadAll();
    final collections = LiveCollections(db: db, library: library, server: server, address: () async => null, downloads: () async => dir);
    final file = await collections.originalFile(photos.single);
    expect(await file!.readAsString(), 'the phone copy', reason: 'no server needed (address is null here)');
  });

  test('a new empty album shows', () async {
    final library = LiveLibrary(db: db, pictures: PictureCache(server: FakeLibrary(const []), findServer: () async => 'x', dir: () async => throw UnimplementedError()), media: SampleMedia());
    final collections = LiveCollections(db: db, library: library, server: FakeLibrary(const []), address: () async => 'x');
    await collections.createAlbum('dogs', const {});
    final c = await collections.load(await library.loadAll());
    expect(c.albums.map((a) => (a.name, a.photos.length)), [('dogs', 0)]);
  });
}

/// A server whose signed-in account can change.
class _Accounts extends SampleServer {
  _Accounts(this.now);
  final String Function() now;
  @override
  Future<String?> get account async => now();
}

/// The address rules have their own tests; these talk to test servers.
Future<String?> allowAll(Uri _) async => null;

/// A server whose pictures are three bytes, counting how often it's asked.
class _Pictures extends FakeLibrary {
  _Pictures() : super(const []);

  int asked = 0;

  @override
  Future<List<int>?> image(String address, String id, ImageSize size) async {
    asked++;
    await Future<void>.delayed(const Duration(milliseconds: 10));
    return [1, 2, 3];
  }
}

/// Phone media whose files are at [paths] (by phone id).
class _MediaAt extends SampleMedia {
  _MediaAt(this.paths);

  final Map<String, String> paths;

  @override
  Future<String?> pathOf(String id) async => paths[id];
}
