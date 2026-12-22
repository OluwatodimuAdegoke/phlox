package io.github.oluwatodimuadegoke.phlox

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.Context
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.work.CoroutineWorker
import androidx.work.ForegroundInfo
import androidx.work.WorkerParameters
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withTimeoutOrNull
import kotlin.coroutines.resume

/**
 * Runs the backup with Phlox closed, the way the Immich app does: starts a
 * hidden Flutter engine and runs the same Dart backup code as the screens
 * (backgroundBackup in lib/background.dart). Shows a notification while it
 * works so Android doesn't stop a long backup halfway.
 */
class BackupWorker(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {
    companion object {
        private const val CHANNEL = "backup"
        private const val NOTE_ID = 7301
        private const val PROBLEMS = "problems"
        private const val PROBLEM_ID = 7302
        private const val TAG = "PhloxBackup"

        @Volatile var appVisible = false

        // One backup at a time: the app's ("app") or one worker run's
        // ("worker:<its id>"; two runs can start together). Each claims it
        // before a pass and releases it after.
        private val lock = Any()
        private var holder: String? = null

        fun claim(who: String): Boolean = synchronized(lock) {
            if (holder == null || holder == who) {
                holder = who
                true
            } else false
        }

        fun release(who: String) = synchronized(lock) { if (holder == who) holder = null }

    }

    private val main = Handler(Looper.getMainLooper())

    override suspend fun doWork(): Result {
        val newPhotos = inputData.getBoolean("newPhotos", false)
        if (newPhotos) Schedule.armNewPhotoTrigger(applicationContext)
        // Phlox on a lit screen backs up by itself; behind the lock screen
        // it may be held back, so the worker goes ahead then.
        val screenOn = (applicationContext.getSystemService(Context.POWER_SERVICE) as PowerManager).isInteractive
        if (appVisible && screenOn) {
            Log.i(TAG, "skipped: phlox is on screen")
            return Result.success()
        }
        val handOff = inputData.getBoolean("handOff", false)
        val me = "worker:$id"
        if (!claim(me)) {
            // Handed over by Phlox, which is finishing its file: wait for it
            // (waits grow by 30 s each time: about 15 minutes in all).
            if (handOff && runAttemptCount < 7) {
                Log.i(TAG, "hand-off: waiting for phlox to finish its file")
                return Result.retry()
            }
            Log.i(TAG, "skipped: a backup is already going")
            return Result.success()
        }
        Log.i(TAG, "started (${if (handOff) "handed over by phlox" else if (newPhotos) "new photos" else "safety check"})")
        try {
            try {
                setForeground(foregroundInfo(note("looking for new photos", null, 0, 0)))
            } catch (e: Exception) {
                // Android may refuse from the background; then it simply runs
                // without the notification, within WorkManager's time limit.
            }
            val ok = withTimeoutOrNull(55 * 60 * 1000L) { runDart() }
            Log.i(TAG, "finished: ${when (ok) { true -> "ok"; false -> "with an error"; null -> "out of time" }}")
            return Result.success()
        } finally {
            release(me)
            // A progress notification posted without the foreground service
            // would otherwise stay.
            (applicationContext.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(NOTE_ID)
        }
    }

    private suspend fun runDart(): Boolean = suspendCancellableCoroutine { cont ->
        var engine: FlutterEngine? = null
        main.post {
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(applicationContext)
            loader.ensureInitializationComplete(applicationContext, null)
            val e = FlutterEngine(applicationContext)
            engine = e
            WifiNow.register(e.dartExecutor.binaryMessenger, applicationContext)
            MethodChannel(e.dartExecutor.binaryMessenger, "phlox/background").setMethodCallHandler { call, result ->
                when (call.method) {
                    "progress" -> {
                        val done = call.argument<Int>("done") ?: 0
                        val total = call.argument<Int>("total") ?: 0
                        val name = call.argument<String>("name")
                        Log.i(TAG, "progress $done of $total")
                        show(note(if (total > done) "backing up · $done of $total" else "all backed up", name, done, total))
                        result.success(null)
                    }
                    "problem" -> {
                        problem(call.argument<String>("text") ?: "")
                        result.success(null)
                    }
                    "finished" -> {
                        result.success(null)
                        main.post { e.destroy() }
                        engine = null
                        MainActivity.backgroundDone()
                        if (cont.isActive) cont.resume(call.argument<Boolean>("ok") ?: true)
                    }
                    else -> result.notImplemented()
                }
            }
            e.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "package:phlox/background.dart", "backgroundBackup"))
        }
        cont.invokeOnCancellation { main.post { engine?.destroy() } }
    }

    private fun note(title: String, file: String?, done: Int, total: Int): android.app.Notification {
        val manager = applicationContext.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && manager.getNotificationChannel(CHANNEL) == null) {
            manager.createNotificationChannel(NotificationChannel(CHANNEL, "Backup", NotificationManager.IMPORTANCE_LOW))
        }
        return NotificationCompat.Builder(applicationContext, CHANNEL)
            .setSmallIcon(R.drawable.ic_launcher_monochrome)
            .setContentTitle(title)
            .setContentText(file)
            .setOnlyAlertOnce(true)
            .setOngoing(true)
            .setSilent(true)
            .setProgress(total, done, total == 0)
            .setContentIntent(openBackup(1))
            .build()
    }

    /// A problem the backup can't fix by itself: told once, and a tap opens the backup screen.
    private fun problem(text: String) {
        val manager = applicationContext.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && manager.getNotificationChannel(PROBLEMS) == null) {
            manager.createNotificationChannel(NotificationChannel(PROBLEMS, "Backup problems", NotificationManager.IMPORTANCE_DEFAULT))
        }
        val n = NotificationCompat.Builder(applicationContext, PROBLEMS)
            .setSmallIcon(R.drawable.ic_launcher_monochrome)
            .setContentTitle("backup needs you")
            .setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setContentIntent(openBackup(2))
            .setAutoCancel(true)
            .build()
        try {
            manager.notify(PROBLEM_ID, n)
        } catch (e: SecurityException) {
            // Notifications not allowed.
        }
    }

    /// A tap opens Phlox on its backup screen (MainActivity passes it on).
    private fun openBackup(request: Int): PendingIntent {
        val open = Intent(applicationContext, MainActivity::class.java)
            .setAction(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
            .putExtra(MainActivity.OPEN, "backup")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(applicationContext, request, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    }

    private fun show(n: android.app.Notification) {
        try {
            val manager = applicationContext.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.notify(NOTE_ID, n)
        } catch (e: SecurityException) {
            // Notifications not allowed: backup goes on without them.
        }
    }

    private fun foregroundInfo(n: android.app.Notification) =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) ForegroundInfo(NOTE_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC) else ForegroundInfo(NOTE_ID, n)
}
