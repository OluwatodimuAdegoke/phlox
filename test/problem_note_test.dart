import 'package:flutter_test/flutter_test.dart';
import 'package:thread/data/backup/problem_note.dart';

void main() {
  final now = DateTime(2026, 12, 18, 12);
  String? say({String? waitingFor, int failures = 0, DateTime? lastDone, int waiting = 0}) =>
      problemNote(waitingFor: waitingFor, newFailures: failures, lastDone: lastDone, waiting: waiting, now: now);

  test('all fine says nothing', () {
    expect(say(), isNull);
    expect(say(waitingFor: 'wi-fi', waiting: 3), isNull, reason: 'waiting for wi-fi is normal');
  });

  test('sign in, photo access and failures are told', () {
    expect(say(waitingFor: 'sign in'), contains('signed out'));
    expect(say(waitingFor: 'photo access'), contains('see your photos'));
    expect(say(failures: 1), "1 file couldn't be backed up");
    expect(say(failures: 4), "4 files couldn't be backed up");
  });

  test('a quiet server is told only after a day', () {
    expect(say(waitingFor: 'the server', waiting: 5, lastDone: now.subtract(const Duration(hours: 3))), isNull);
    expect(say(waitingFor: 'the server', waiting: 5, lastDone: now.subtract(const Duration(days: 2))), contains('5 waiting'));
    expect(say(waitingFor: 'the server', waiting: 0, lastDone: now.subtract(const Duration(days: 2))), isNull);
  });
}
