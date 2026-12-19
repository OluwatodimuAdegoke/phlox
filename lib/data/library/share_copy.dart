import 'dart:io';

import 'package:flutter/services.dart';

/// A copy of a photo or video to share, without where it was taken. The
/// original (on the phone and on the Pi) keeps its location.
///
/// Photos: Android removes the GPS from a copy (a HEIC is sent as a JPEG,
/// since Android can't rewrite HEIC); a motion photo's hidden video is
/// cleaned like a video. Videos: the location boxes are blanked in a copy,
/// here.
///
/// The copy is named like the photo (without Thread's id prefix).
Future<File> withoutLocation(File file, Directory into, {required bool isVideo}) async {
  await into.create(recursive: true);
  final name = shareName(file);
  if (isVideo) {
    final copy = await file.copy('${into.path}/$name');
    final blanked = await blankMp4Location(copy);
    if (blanked < 0) {
      await copy.delete();
      throw const FormatException("not a video thread can clean");
    }
    return copy;
  }
  final path = await const MethodChannel('thread/share').invokeMethod<String>('stripLocation', {'path': file.path, 'dir': into.path, 'name': name});
  if (path == null) throw StateError('no copy');
  final copy = File(path);
  await blankHiddenVideos(copy);
  return copy;
}

/// The name to share a file under: a downloaded original's name starts
/// with its Immich id, which is no one else's business.
String shareName(File file) => file.path.split('/').last.replaceFirst(RegExp(r'^[0-9a-fA-F-]{36}_'), '');

/// Motion photos (Samsung, Google) are a JPEG with a short MP4 appended,
/// which has its own location: every MP4 found inside is cleaned. Returns
/// how many location boxes it blanked.
Future<int> blankHiddenVideos(File file) async {
  final bytes = await file.readAsBytes();
  var blanked = 0;
  // An MP4 starts with a box whose type is ftyp, 4 bytes after its start.
  for (var at = bytes.indexOfSequence(_ftyp, 8); at >= 0; at = bytes.indexOfSequence(_ftyp, at + 4)) {
    final found = await blankMp4Location(file, start: at - 4);
    if (found > 0) blanked += found;
  }
  return blanked;
}

final _ftyp = 'ftyp'.codeUnits;

extension on List<int> {
  int indexOfSequence(List<int> needle, int from) {
    outer:
    for (var i = from; i <= length - needle.length; i++) {
      for (var j = 0; j < needle.length; j++) {
        if (this[i + j] != needle[j]) continue outer;
      }
      return i;
    }
    return -1;
  }
}

/// Boxes inside which an MP4's location can be.
const _containers = {'moov', 'trak', 'udta'};

/// Boxes that are a location: Android and Samsung write `©xyz`; `loci` is
/// the 3GPP one.
const _locations = {'\u00a9xyz', 'loci'};

/// Renames every location box in this MP4 (or MOV) to `free`, which
/// players skip, and zeroes what was in it; nothing moves, so the video plays as before. Also blanks
/// QuickTime `meta` boxes that hold a location key. Returns how many it
/// blanked, or -1 if this isn't an MP4. [start]: where the MP4 begins
/// (inside a motion photo).
Future<int> blankMp4Location(File file, {int start = 0}) async {
  final raf = await file.open(mode: FileMode.append);
  try {
    final length = await raf.length();
    await raf.setPosition(start + 4);
    final first = String.fromCharCodes(await raf.read(4));
    if (!{'ftyp', 'moov', 'mdat', 'wide', 'free', 'skip'}.contains(first)) return -1;
    var blanked = 0;

    Future<void> walk(int start, int end, String parent) async {
      var at = start;
      while (at + 8 <= end) {
        await raf.setPosition(at);
        final head = ByteData.sublistView(Uint8List.fromList(await raf.read(16)));
        if (head.lengthInBytes < 8) return;
        var size = head.getUint32(0);
        final type = String.fromCharCodes(head.buffer.asUint8List(4, 4));
        var header = 8;
        if (size == 1) {
          if (head.lengthInBytes < 16) return;
          size = head.getUint64(8);
          header = 16;
        } else if (size == 0) {
          size = end - at;
        }
        if (size < header || at + size > end) return;
        final isLocation = _locations.contains(type) && parent == 'udta';
        final isLocationMeta = type == 'meta' && await _mentionsLocation(raf, at + header, size - header);
        if (isLocation || isLocationMeta) {
          await raf.setPosition(at + 4);
          await raf.writeFrom('free'.codeUnits);
          // And its contents zeroed: a renamed box would still hold the numbers.
          await raf.setPosition(at + header);
          for (var left = size - header; left > 0; left -= 65536) {
            await raf.writeFrom(Uint8List(left < 65536 ? left : 65536));
          }
          blanked++;
        } else if (_containers.contains(type)) {
          await walk(at + header, at + size, type);
        }
        at += size;
      }
    }

    await walk(start, length, '');
    return blanked;
  } finally {
    await raf.close();
  }
}

/// Whether a box's contents (read up to 64 KB) name a location key, such as
/// com.apple.quicktime.location.ISO6709.
Future<bool> _mentionsLocation(RandomAccessFile raf, int start, int length) async {
  await raf.setPosition(start);
  final bytes = await raf.read(length.clamp(0, 65536));
  return String.fromCharCodes(bytes).toLowerCase().contains('location');
}
