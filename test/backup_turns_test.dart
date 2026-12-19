import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:thread/data/backup/background_schedule.dart';

void main() {
  late Completer<bool> asked;
  late List<String> log;
  late BackupTurns turns;

  setUp(() {
    log = [];
    turns = BackupTurns(
      claim: () {
        log.add('claim');
        asked = Completer<bool>();
        return asked.future;
      },
      release: () async => log.add('release'),
      run: () async {
        log.add('run');
        await Future<void>.delayed(Duration.zero);
      },
      skipped: () => log.add('skipped'),
    );
  });

  test('no pass starts before the lock is granted; kicks while waiting are covered by the pass that follows', () async {
    final first = turns.kick();
    await turns.kick();
    await turns.kick();
    expect(log, ['claim'], reason: 'the others wait for this one');
    asked.complete(true);
    await first;
    expect(log, ['claim', 'run', 'release']);
  });

  test('a kick during a pass makes one more pass before letting go', () async {
    final first = turns.kick();
    asked.complete(true);
    await Future<void>.delayed(Duration.zero);
    expect(log, ['claim', 'run']);
    await turns.kick();
    await turns.kick();
    await first;
    expect(log, ['claim', 'run', 'run', 'release']);
  });

  test("when the worker has it, nothing runs here, and the next kick asks again", () async {
    final first = turns.kick();
    await turns.kick();
    asked.complete(false);
    await first;
    expect(log, ['claim', 'skipped']);
    final next = turns.kick();
    asked.complete(true);
    await next;
    expect(log, ['claim', 'skipped', 'claim', 'run', 'release']);
  });
}
