package io.github.oluwatodimuadegoke.phlox

import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.provider.MediaStore
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        /// Which screen a notification tap asks for ("backup").
        const val OPEN = "phlox.open"

        // Tells the open screens that a background run finished: what it
        // wrote to the phone's database doesn't reach them by itself.
        private var events: MethodChannel? = null

        /// On the main thread.
        fun backgroundDone() {
            events?.invokeMethod("backgroundDone", null)
        }
    }

    // Tells the screens which screen a notification asked for: asked once at
    // start ("initial"), then sent ("open") when a tap reaches a running Phlox.
    private var opener: MethodChannel? = null
    private var waiting: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        events = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "phlox/events")
        WifiNow.register(flutterEngine.dartExecutor.binaryMessenger, this)
        waiting = intent?.getStringExtra(OPEN)
        opener = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "phlox/open").also {
            it.setMethodCallHandler { call, result ->
                if (call.method != "initial") return@setMethodCallHandler result.notImplemented()
                result.success(waiting)
                waiting = null
            }
        }
        // The screens tell Android when to wake the backup up.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "phlox/schedule").setMethodCallHandler { call, result ->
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
                "handOff" -> {
                    Schedule.handOff(applicationContext)
                    result.success(null)
                }
                "claim" -> result.success(BackupWorker.claim("app"))
                "release" -> {
                    BackupWorker.release("app")
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        // "Media management": allowed or not (null before Android 12), and
        // Android's page to allow it.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "phlox/manage").setMethodCallHandler { call, result ->
            when (call.method) {
                "allowed" -> result.success(if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) MediaStore.canManageMedia(this) else null)
                "open" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        runCatching { startActivity(Intent(Settings.ACTION_REQUEST_MANAGE_MEDIA, Uri.parse("package:$packageName"))) }
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        // A photo to the editor the person picks.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "phlox/edit").setMethodCallHandler { call, result ->
            if (call.method != "edit") return@setMethodCallHandler result.notImplemented()
            val isVideo = call.argument<Boolean>("isVideo") ?: false
            val mediaId = call.argument<String>("mediaId")?.toLongOrNull()
            val path = call.argument<String>("path")
            val answer = runCatching {
                when {
                    mediaId != null -> EditHandOff.phoneCopy(this, mediaId, isVideo)
                    path != null -> EditHandOff.file(this, path, isVideo)
                    else -> false
                }
            }
            answer.fold({ result.success(it) }, { result.error("edit", it.message, null) })
        }
        // Copies of photos to share, without their location: off the main thread.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "phlox/share").setMethodCallHandler { call, result ->
            if (call.method != "stripLocation") return@setMethodCallHandler result.notImplemented()
            val path = call.argument<String>("path")!!
            val dir = call.argument<String>("dir")!!
            val name = call.argument<String>("name") ?: java.io.File(path).name
            worker.execute {
                val answer = runCatching { ShareCopy.stripLocation(path, dir, name) }
                runOnUiThread {
                    answer.fold({ result.success(it) }, { result.error("strip", it.message, null) })
                }
            }
        }
    }

    private val worker = java.util.concurrent.Executors.newSingleThreadExecutor()

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.getStringExtra(OPEN)?.let { opener?.invokeMethod("open", it) }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        // The screens are gone: a pass of theirs can't be running.
        BackupWorker.release("app")
        events = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun isCharging(): Boolean {
        val battery = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED)) ?: return false
        val status = battery.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        return status == BatteryManager.BATTERY_STATUS_CHARGING || status == BatteryManager.BATTERY_STATUS_FULL
    }

    // While Phlox is on screen it backs up by itself, so the worker isn't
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
