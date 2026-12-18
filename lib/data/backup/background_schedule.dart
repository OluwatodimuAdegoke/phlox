import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings.dart';

/// Tells Android when to wake the backup with Thread closed.
abstract interface class BackgroundSchedule {
  /// On while set up and not paused, with the settings' conditions; off
  /// otherwise.
  Future<void> apply(AppSettings s);

  /// Whether a background backup is running right now.
  Future<bool> runningInBackground();

  /// Whether the phone is charging.
  Future<bool> charging();
}

/// Tests and previews: nothing to schedule.
class NoSchedule implements BackgroundSchedule {
  @override
  Future<void> apply(AppSettings s) async {}
  @override
  Future<bool> runningInBackground() async => false;
  @override
  Future<bool> charging() async => true;
}

/// The real phone (MainActivity.kt, Schedule.kt).
class AndroidSchedule implements BackgroundSchedule {
  static const _channel = MethodChannel('thread/schedule');

  @override
  Future<void> apply(AppSettings s) async {
    if (!s.setupDone || s.backupPaused) {
      await _channel.invokeMethod('cancel');
    } else {
      await _channel.invokeMethod('apply', {'everyMinutes': s.checkEveryMinutes, 'wifiOnly': s.wifiOnly, 'chargingOnly': s.chargingOnly});
    }
  }

  @override
  Future<bool> runningInBackground() async => await _channel.invokeMethod<bool>('backgroundRunning') ?? false;

  @override
  Future<bool> charging() async => await _channel.invokeMethod<bool>('charging') ?? false;
}

final backgroundScheduleProvider = Provider<BackgroundSchedule>((ref) => NoSchedule());
