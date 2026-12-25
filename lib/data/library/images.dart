import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../repositories.dart';

/// Pictures from the Pi, kept on the phone once fetched so scrolling back
/// doesn't fetch them again. At most [maxBytes]; past that the oldest
/// fetched go first.
class PictureCache {
  PictureCache({required this.server, required this.findServer, required this.dir, this.maxBytes = 500 * 1000 * 1000});

  final LibraryServer server;
  final Future<String?> Function() findServer;

  /// Where they're kept (the app's cache folder: Android may also clear it
  /// when storage runs low).
  final Future<Directory> Function() dir;
  final int maxBytes;

  static const _parallel = 6;
  int _active = 0;

  // Newest request first: what's on screen now beats what scrolled past.
  final _queue = ListQueue<Completer<void>>();
  int? _bytes;
  bool _trimming = false;

  /// Pictures being fetched now, by file: asked for twice at once (two
  /// sizes on screen), they're fetched once.
  final _fetching = <String, Future<Uint8List?>>{};

  File _file(Directory folder, String id, ImageSize size) => File('${folder.path}/${id}_${size.name}');

  Future<Uint8List?> load(String id, ImageSize size) async {
    if (!isServerId(id)) return null;
    final folder = await dir();
    final file = _file(folder, id, size);
    if (await file.exists()) {
      try {
        return await file.readAsBytes();
      } on FileSystemException {
        // Fetched again below.
      }
    }
    // A block body: remove() hands back this same future, and returning it
    // would make whenComplete wait on itself forever.
    return _fetching[file.path] ??= _fetch(folder, file, id, size).whenComplete(() {
      _fetching.remove(file.path);
    });
  }

  Future<Uint8List?> _fetch(Directory folder, File file, String id, ImageSize size) async {
    await _turn();
    try {
      final address = await findServer();
      if (address == null) return null;
      final bytes = await server.image(address, id, size);
      if (bytes == null) return null;
      final data = Uint8List.fromList(bytes);
      // Written next to it, then renamed: if Phlox is stopped halfway, no
      // cut-off picture is kept.
      final part = File('${file.path}.part');
      await part.writeAsBytes(data, flush: true);
      await part.rename(file.path);
      // Only bookkeeping: the picture is saved, so it shows whatever happens here.
      try {
        _bytes = (_bytes ?? await folderSize(folder)) + data.length;
        if (_bytes! > maxBytes) unawaited(_trim(folder));
      } on Object {
        _bytes = null;
      }
      return data;
    } finally {
      _done();
    }
  }

  Future<void> _turn() {
    if (_active < _parallel) {
      _active++;
      return Future.value();
    }
    final c = Completer<void>();
    _queue.addFirst(c);
    return c.future;
  }

  void _done() {
    if (_queue.isNotEmpty) {
      _queue.removeFirst().complete();
    } else {
      _active--;
    }
  }

  /// Drops the oldest fetched until under 80% of the limit.
  Future<void> _trim(Directory d) async {
    if (_trimming) return;
    _trimming = true;
    try {
      _bytes = await trimFolder(d, maxBytes: (maxBytes * 0.8).round());
    } finally {
      _trimming = false;
    }
  }

  /// Drops one picture (it didn't decode), so it's fetched again.
  Future<void> forget(String id, ImageSize size) async {
    if (!isServerId(id)) return;
    final f = _file(await dir(), id, size);
    if (await f.exists()) await f.delete();
  }

  /// Everything kept, in bytes.
  Future<int> usage() async => _bytes = await folderSize(await dir());

  Future<void> clear() async {
    final d = await dir();
    await for (final f in d.list()) {
      try {
        await f.delete();
      } on FileSystemException {
        // In use.
      }
    }
    _bytes = 0;
  }
}

final _uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', caseSensitive: false);

/// Whether [id] is a server photo's id (a UUID). Phone photos have
/// Android's numbers. Only these ever become file names.
bool isServerId(String id) => _uuid.hasMatch(id);

/// Bytes of the files in [d] (0 when it doesn't exist). A file that goes
/// while it's counted (a download renaming its part file) is skipped.
Future<int> folderSize(Directory d) async {
  if (!await d.exists()) return 0;
  var n = 0;
  await for (final f in d.list()) {
    if (f is! File) continue;
    try {
      n += await f.length();
    } on FileSystemException {
      // Gone meanwhile.
    }
  }
  return n;
}

/// Deletes files older than [maxAge], then the oldest until the folder is
/// under [maxBytes]. Files in use are left for next time. Returns what's
/// left, in bytes.
Future<int> trimFolder(Directory d, {required int maxBytes, Duration? maxAge}) async {
  if (!await d.exists()) return 0;
  final files = <(File, DateTime, int)>[];
  await for (final f in d.list()) {
    if (f is! File) continue;
    final st = await f.stat();
    // Gone meanwhile: stat says notFound instead of failing.
    if (st.type == FileSystemEntityType.notFound) continue;
    files.add((f, st.modified, st.size));
  }
  files.sort((a, b) => a.$2.compareTo(b.$2));
  var total = files.fold<int>(0, (n, f) => n + f.$3);
  final tooOld = maxAge == null ? null : DateTime.now().subtract(maxAge);
  for (final (f, modified, size) in files) {
    if (total <= maxBytes && (tooOld == null || modified.isAfter(tooOld))) break;
    try {
      await f.delete();
      total -= size;
    } on FileSystemException {
      // In use; next time.
    }
  }
  return total;
}

/// A picture from the Pi, through [PictureCache]. With [phoneId], the
/// phone's own copy is shown when it's still there: instant, and with the
/// server off too; the server's only when the file is gone from the phone.
@immutable
class ServerImage extends ImageProvider<ServerImage> {
  const ServerImage(this.cache, this.id, this.size, {this.phoneId, this.media});

  final PictureCache cache;
  final String id;
  final ImageSize size;
  final String? phoneId;
  final PhoneMedia? media;

  @override
  Future<ServerImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(ServerImage key, ImageDecoderCallback decode) => MultiFrameImageStreamCompleter(
        codec: _codec(decode),
        scale: 1,
        debugLabel: '$id ${size.name}',
      );

  Future<ui.Codec> _codec(ImageDecoderCallback decode) async {
    if (phoneId != null && media != null) {
      try {
        final mine = size == ImageSize.thumbnail ? await media!.thumbnail(phoneId!, size: 400) : await media!.preview(phoneId!);
        if (mine != null && mine.isNotEmpty) return await decode(await ui.ImmutableBuffer.fromUint8List(mine));
      } on Object {
        // Gone from the phone, or unreadable: the server's copy below.
      }
    }
    final bytes = await cache.load(id, size);
    if (bytes == null || bytes.isEmpty) throw StateError('no picture');
    try {
      return await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
    } on Object {
      await cache.forget(id, size);
      rethrow;
    }
  }

  // The same picture whichever address it came from.
  @override
  bool operator ==(Object other) => other is ServerImage && other.id == id && other.size == size;

  @override
  int get hashCode => Object.hash(id, size);
}

/// A picture of a photo on the phone, made by Android.
@immutable
class PhoneImage extends ImageProvider<PhoneImage> {
  const PhoneImage(this.media, this.id, {this.preview = false});

  final PhoneMedia media;
  final String id;
  final bool preview;

  @override
  Future<PhoneImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(PhoneImage key, ImageDecoderCallback decode) => MultiFrameImageStreamCompleter(codec: _codec(decode), scale: 1, debugLabel: 'phone $id');

  Future<ui.Codec> _codec(ImageDecoderCallback decode) async {
    final bytes = preview ? await media.preview(id) : await media.thumbnail(id, size: 400);
    if (bytes == null || bytes.isEmpty) throw StateError('no picture');
    return decode(await ui.ImmutableBuffer.fromUint8List(bytes));
  }

  @override
  bool operator ==(Object other) => other is PhoneImage && other.id == id && other.preview == preview;

  @override
  int get hashCode => Object.hash('phone', id, preview);
}
