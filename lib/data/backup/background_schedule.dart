import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings.dart';

/// Tells Android when to wake the backup with Phlox closed.
abstract interface class BackgroundSchedule {
  /// On while set up and not paused, with the settings' conditions; off
  /// otherwise.
  Future<void> apply(AppSettings s);

  /// Takes the one-backup-at-a-time lock for the screens' backup; false
  /// while the background backup has it. Give it back with [release].
  Future<bool> claim();
  Future<void> release();

  /// Whether the phone is charging.
  Future<bool> charging();

  /// Phlox was left with files still waiting: start the background worker
  /// now, instead of at its next check. It waits for the screens' backup
  /// to let go of the lock.
  Future<void> handOff();
}

/// Tests and previews: nothing to schedule.
class NoSchedule implements BackgroundSchedule {
  @override
  Future<void> apply(AppSettings s) async {}
  @override
  Future<bool> claim() async => true;
  @override
  Future<void> release() async {}
  @override
  Future<bool> charging() async => true;
  @override
  Future<void> handOff() async {}
}

/// The real phone (MainActivity.kt, Schedule.kt).
class AndroidSchedule implements BackgroundSchedule {
  static const _channel = MethodChannel('phlox/schedule');

  @override
  Future<void> apply(AppSettings s) async {
    if (!s.setupDone || s.backupPaused) {
      await _channel.invokeMethod('cancel');
    } else {
      await _channel.invokeMethod('apply', {'everyMinutes': s.checkEveryMinutes, 'wifiOnly': s.wifiOnly, 'chargingOnly': s.chargingOnly});
    }
  }

  @override
  Future<bool> claim() async => await _channel.invokeMethod<bool>('claim') ?? true;

  @override
  Future<void> release() => _channel.invokeMethod('release');

  @override
  Future<bool> charging() async => await _channel.invokeMethod<bool>('charging') ?? false;

  @override
  Future<void> handOff() => _channel.invokeMethod('handOff');
}

final backgroundScheduleProvider = Provider<BackgroundSchedule>((ref) => NoSchedule());

/// Backups on this side, one at a time, and never while the background
/// worker's: the shared lock is asked for first, and no pass starts until
/// it's granted. Kicks that come in meanwhile become one more pass.
class BackupTurns {
  BackupTurns({required this.claim, required this.release, required this.run, this.skipped});

  final Future<bool> Function() claim;
  final Future<void> Function() release;
  final Future<void> Function() run;
  final void Function()? skipped;

  /// Asking for, or holding, the lock.
  var _claimed = false;

  /// A kick came in meanwhile: one more pass before letting go.
  var _again = false;

  Future<void> kick() async {
    if (_claimed) {
      _again = true;
      return;
    }
    _claimed = true;
    _again = false;
    final bool granted;
    try {
      granted = await claim();
    } on Object {
      _claimed = false;
      return;
    }
    // A background backup that's already going finishes on its own.
    if (!granted) {
      _claimed = false;
      skipped?.call();
      return;
    }
    try {
      do {
        _again = false;
        try {
          await run();
        } on Object {
          // Shown through the engine's state.
        }
      } while (_again);
    } finally {
      _claimed = false;
      await release();
    }
  }
}
