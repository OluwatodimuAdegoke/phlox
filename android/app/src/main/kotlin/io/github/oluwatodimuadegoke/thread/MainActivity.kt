package io.github.oluwatodimuadegoke.thread

import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The screens tell Android when to wake the backup up.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "thread/schedule").setMethodCallHandler { call, result ->
            when (call.method) {
                "apply" -> {
                    Schedule.apply(
                        applicationContext,
                        everyMinutes = (call.argument<Int>("everyMinutes") ?: 15).toLong(),
                        wifiOnly = call.argument<Boolean>("wifiOnly") ?: true,
                        charging = call.argument<Boolean>("chargingOnly") ?: false,
                    )
                    result.success(null)
                }
                "cancel" -> {
                    Schedule.cancel(applicationContext)
                    result.success(null)
                }
                "charging" -> result.success(isCharging())
                "claim" -> result.success(BackupWorker.claim("app"))
                "release" -> {
                    BackupWorker.release("app")
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        // The screens are gone: a pass of theirs can't be running.
        BackupWorker.release("app")
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun isCharging(): Boolean {
        val battery = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED)) ?: return false
        val status = battery.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        return status == BatteryManager.BATTERY_STATUS_CHARGING || status == BatteryManager.BATTERY_STATUS_FULL
    }

    // While Thread is on screen it backs up by itself, so the worker isn't
    // even started then (the shared claim covers the rest).
    override fun onResume() {
        super.onResume()
        BackupWorker.appVisible = true
    }

    override fun onPause() {
        BackupWorker.appVisible = false
        super.onPause()
    }
}
