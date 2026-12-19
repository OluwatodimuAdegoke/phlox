import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thread/data/models.dart';

Photo p(String id, DateTime t) => Photo(id: id, image: const AssetImage('x'), width: 4, height: 3, takenAt: t);

void main() {
  test('groups photos by month, newest first', () {
    final groups = MonthGroup.group([
      p('a', DateTime(2026, 11, 3)),
      p('b', DateTime(2026, 12, 1)),
      p('c', DateTime(2026, 12, 9)),
      p('d', DateTime(2025, 12, 25)),
    ]);
    expect(groups.map((g) => g.key), ['2026-12', '2026-11', '2025-12']);
    expect(groups.first.photos.map((x) => x.id), ['c', 'b']);
    final now = DateTime(2026, 12, 18);
    expect(groups.first.label(now), 'december');
    expect(groups.last.label(now), 'december 2025');
    expect(groups.last.shortLabel(now), 'dec 25');
  });

  test('backup status label', () {
    expect(const BackupStatus(done: 31, total: 43, network: 'wi-fi', running: true).label, 'backing up · 31 of 43');
    expect(const BackupStatus(done: 43, total: 43, network: 'wi-fi', running: false).label, 'all backed up');
  });

  test('server addresses get http:// when typed without it', () {
    expect(normalizeAddress(' 192.168.1.20:2283/ '), 'http://192.168.1.20:2283');
    expect(normalizeAddress('https://photos:2283'), 'https://photos:2283');
    expect(normalizeAddress(''), '');
  });

  test('backup line never says all backed up before counting', () {
    expect(const BackupStatus(done: 0, total: 0, network: 'wi-fi', running: true).label, 'nothing to back up yet');
    expect(const BackupStatus(done: 5, total: 5, network: 'wi-fi', running: true).label, 'all backed up');
    expect(const BackupStatus(done: 2, total: 5, network: 'wi-fi', running: true, waitingFor: 'wi-fi').label, 'waiting for wi-fi · 2 of 5');
  });
}
