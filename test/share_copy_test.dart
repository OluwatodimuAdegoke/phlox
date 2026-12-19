import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:thread/data/library/share_copy.dart';

/// One MP4 box.
List<int> box(String type, List<int> body) {
  final size = ByteData(4)..setUint32(0, 8 + body.length);
  return [...size.buffer.asUint8List(), ...type.codeUnits, ...body];
}

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('share'));
  tearDown(() => dir.delete(recursive: true));

  test("a phone video's location is blanked; the rest stays", () async {
    // Laid out like a Samsung phone video.
    final where = '\u0000\u0012\u0015\u00c7+32.3625-086.2919/'.codeUnits;
    final keys = box('meta', [...box('hdlr', List.filled(25, 0)), ...box('keys', 'com.android.version'.codeUnits)]);
    final bytes = [
      ...box('ftyp', 'isom'.codeUnits),
      ...box('mdat', List.filled(64, 7)),
      ...box('moov', [
        ...box('mvhd', List.filled(20, 0)),
        ...box('udta', [...box('auth', 'Samsung SM-S906U'.codeUnits), ...box('\u00a9xyz', where)]),
        ...keys,
        ...box('trak', box('tkhd', List.filled(20, 0))),
      ]),
    ];
    final file = File('${dir.path}/v.mp4')..writeAsBytesSync(bytes);
    expect(await blankMp4Location(file), 1);
    final after = file.readAsBytesSync();
    expect(after.length, bytes.length, reason: 'nothing moves, so it still plays');
    final text = String.fromCharCodes(after);
    expect(text, isNot(contains('\u00a9xyz')));
    expect(text, isNot(contains('+32.3625')), reason: 'the numbers are gone, not just hidden');
    expect(text, contains('free'));
    expect(text, contains('Samsung SM-S906U'), reason: 'other details stay');
    expect(text, contains('com.android.version'), reason: 'meta without a location stays');
  });

  test('an iPhone-style location key is blanked too', () async {
    final meta = box('meta', box('keys', 'com.apple.quicktime.location.ISO6709'.codeUnits));
    final file = File('${dir.path}/v.mov')..writeAsBytesSync([...box('ftyp', 'qt  '.codeUnits), ...box('moov', meta)]);
    expect(await blankMp4Location(file), 1);
    expect(String.fromCharCodes(file.readAsBytesSync()), isNot(contains('meta')));
  });

  test("a file that isn't an MP4 is refused, not shared as it is", () async {
    final file = File('${dir.path}/x.mp4')..writeAsBytesSync(List.filled(40, 1));
    expect(await blankMp4Location(file), -1);
    expect(() => withoutLocation(file, Directory('${dir.path}/out'), isVideo: true), throwsFormatException);
  });

  test("a motion photo's hidden video loses its location too", () async {
    final where = '\u0000\u0012\u0015\u00c7+32.3625-086.2919/'.codeUnits;
    final video = [
      ...box('ftyp', 'isom'.codeUnits),
      ...box('mdat', List.filled(32, 7)),
      ...box('moov', box('udta', box('\u00a9xyz', where))),
    ];
    // JPEG, then Samsung's marker, then the video, then Samsung's trailer.
    final bytes = [0xff, 0xd8, ...List.filled(100, 3), 0xff, 0xd9, ...'MotionPhoto_Data'.codeUnits, ...video, ...'SEFHjunk'.codeUnits];
    final file = File('${dir.path}/p.jpg')..writeAsBytesSync(bytes);
    expect(await blankHiddenVideos(file), 1);
    final after = file.readAsBytesSync();
    expect(after.length, bytes.length);
    expect(String.fromCharCodes(after), isNot(contains('+32.3625')));
    expect(after.sublist(0, 104), bytes.sublist(0, 104), reason: 'the photo itself is untouched');
  });

  test('a plain photo is left alone; shared names lose the id prefix', () async {
    final file = File('${dir.path}/p.jpg')..writeAsBytesSync([0xff, 0xd8, ...List.filled(50, 1), 0xff, 0xd9]);
    expect(await blankHiddenVideos(file), 0);
    expect(shareName(File('/x/0bd2a1c4-5e6f-4a7b-8c9d-0e1f2a3b4c5d_20261218_175619.jpg')), '20261218_175619.jpg');
    expect(shareName(File('/x/20261218_175619.jpg')), '20261218_175619.jpg');
  });
}
