package io.github.oluwatodimuadegoke.phlox

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ContentUris
import android.content.Intent
import android.net.Uri
import android.provider.MediaStore
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import java.io.File

/**
 * Opens a photo in whichever editor the person picks (Android asks, with
 * "always" to skip the question next time). Phlox names no app.
 */
object EditHandOff {
    /** The phone's own copy, by its media id: editors save next to it. */
    fun phoneCopy(activity: Activity, mediaId: Long, isVideo: Boolean): Boolean {
        val base = if (isVideo) MediaStore.Video.Media.EXTERNAL_CONTENT_URI else MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        val uri = ContentUris.withAppendedId(base, mediaId)
        val type = activity.contentResolver.getType(uri) ?: if (isVideo) "video/*" else "image/*"
        // Read only: Phlox can't give away writing it doesn't have.
        return open(activity, uri, type, Intent.FLAG_GRANT_READ_URI_PERMISSION)
    }

    /** A file Phlox downloaded from the server. */
    fun file(activity: Activity, path: String, isVideo: Boolean): Boolean {
        val file = File(path)
        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.files", file)
        val type = MimeTypeMap.getSingleton().getMimeTypeFromExtension(file.extension.lowercase()) ?: if (isVideo) "video/*" else "image/*"
        // Read only too: the editor saves a new copy, and Phlox's download
        // stays the original (share and save use it).
        return open(activity, uri, type, Intent.FLAG_GRANT_READ_URI_PERMISSION)
    }

    private fun open(activity: Activity, uri: Uri, type: String, grant: Int): Boolean {
        val intent = Intent(Intent.ACTION_EDIT).setDataAndType(uri, type).addFlags(grant)
        return try {
            activity.startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }
}
