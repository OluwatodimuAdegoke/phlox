package io.github.oluwatodimuadegoke.phlox

import android.content.Context
import android.provider.MediaStore
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.workDataOf
import java.util.concurrent.TimeUnit

/**
 * When Android wakes the backup up: soon after a new photo or video is
 * saved, and every [everyMinutes] as a safety net (15 is Android's
 * minimum). Wi-fi only and charging only are Android's own conditions,
 * so the worker isn't even started without them.
 */
object Schedule {
    private const val PERIODIC = "phlox-backup-periodic"
    private const val NEW_PHOTOS = "phlox-backup-new-photos"
    private const val HAND_OFF = "phlox-backup-hand-off"
    private const val PREFS = "phlox_schedule"

    fun apply(context: Context, everyMinutes: Long, wifiOnly: Boolean, charging: Boolean) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        // Phlox calls this every time it opens. Replacing the new-photo job
        // then would drop a trigger that's waiting to fire, so it's only
        // replaced when its conditions changed.
        val same = prefs.getBoolean("on", false) && prefs.getBoolean("wifiOnly", true) == wifiOnly && prefs.getBoolean("charging", false) == charging
        prefs.edit()
            .putBoolean("on", true)
            .putBoolean("wifiOnly", wifiOnly)
            .putBoolean("charging", charging)
            .apply()
        val periodic = PeriodicWorkRequestBuilder<BackupWorker>(everyMinutes.coerceAtLeast(15), TimeUnit.MINUTES)
            .setConstraints(constraints(wifiOnly, charging, newPhotos = false))
            .build()
        WorkManager.getInstance(context).enqueueUniquePeriodicWork(PERIODIC, ExistingPeriodicWorkPolicy.UPDATE, periodic)
        armNewPhotoTrigger(context, if (same) ExistingWorkPolicy.KEEP else ExistingWorkPolicy.REPLACE)
    }

    fun cancel(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean("on", false).apply()
        WorkManager.getInstance(context).cancelUniqueWork(PERIODIC)
        WorkManager.getInstance(context).cancelUniqueWork(NEW_PHOTOS)
    }

    /**
     * A new-photo trigger fires once, so it's set again each run. From a
     * running worker it's queued behind the current run (APPEND_OR_REPLACE):
     * replacing would cancel the run itself.
     */
    fun armNewPhotoTrigger(context: Context, policy: ExistingWorkPolicy = ExistingWorkPolicy.APPEND_OR_REPLACE) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean("on", false)) return
        val request = OneTimeWorkRequestBuilder<BackupWorker>()
            .setConstraints(constraints(prefs.getBoolean("wifiOnly", true), prefs.getBoolean("charging", false), newPhotos = true))
            .setInputData(workDataOf("newPhotos" to true))
            .build()
        WorkManager.getInstance(context).enqueueUniqueWork(NEW_PHOTOS, policy, request)
    }

    /**
     * Phlox was left with files still waiting: run the worker now. It
     * waits (tries again after 30 s, 60 s, …) while Phlox finishes the
     * file it's sending. One at a time: a hand-off already queued or running is kept.
     */
    fun handOff(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean("on", false)) return
        val request = OneTimeWorkRequestBuilder<BackupWorker>()
            .setConstraints(constraints(prefs.getBoolean("wifiOnly", true), prefs.getBoolean("charging", false), newPhotos = false))
            .setBackoffCriteria(BackoffPolicy.LINEAR, 30, TimeUnit.SECONDS)
            .setInputData(workDataOf("handOff" to true))
            .build()
        WorkManager.getInstance(context).enqueueUniqueWork(HAND_OFF, ExistingWorkPolicy.KEEP, request)
    }

    private fun constraints(wifiOnly: Boolean, charging: Boolean, newPhotos: Boolean): Constraints {
        val b = Constraints.Builder()
            .setRequiredNetworkType(if (wifiOnly) NetworkType.UNMETERED else NetworkType.CONNECTED)
            .setRequiresCharging(charging)
        if (newPhotos) {
            b.addContentUriTrigger(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, true)
            b.addContentUriTrigger(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, true)
            // Wait for a burst of photos to finish, but not long.
            b.setTriggerContentUpdateDelay(20, TimeUnit.SECONDS)
            b.setTriggerContentMaxDelay(2, TimeUnit.MINUTES)
        }
        return b.build()
    }
}
