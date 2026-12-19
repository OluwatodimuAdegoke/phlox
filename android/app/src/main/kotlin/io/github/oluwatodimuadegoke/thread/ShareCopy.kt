package io.github.oluwatodimuadegoke.thread

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.os.Build
import androidx.exifinterface.media.ExifInterface
import java.io.File

/** A copy of a photo without where it was taken, for sharing. */
object ShareCopy {
    // Android can rewrite these files' details in place.
    private val rewritable = setOf("image/jpeg", "image/png", "image/webp")

    // No location can be stored in these.
    private val noLocation = setOf("image/gif", "image/bmp", "image/x-ms-bmp")

    private val gpsTags = listOf(
        ExifInterface.TAG_GPS_VERSION_ID, ExifInterface.TAG_GPS_LATITUDE_REF, ExifInterface.TAG_GPS_LATITUDE,
        ExifInterface.TAG_GPS_LONGITUDE_REF, ExifInterface.TAG_GPS_LONGITUDE, ExifInterface.TAG_GPS_ALTITUDE_REF,
        ExifInterface.TAG_GPS_ALTITUDE, ExifInterface.TAG_GPS_TIMESTAMP, ExifInterface.TAG_GPS_SATELLITES,
        ExifInterface.TAG_GPS_STATUS, ExifInterface.TAG_GPS_MEASURE_MODE, ExifInterface.TAG_GPS_DOP,
        ExifInterface.TAG_GPS_SPEED_REF, ExifInterface.TAG_GPS_SPEED, ExifInterface.TAG_GPS_TRACK_REF,
        ExifInterface.TAG_GPS_TRACK, ExifInterface.TAG_GPS_IMG_DIRECTION_REF, ExifInterface.TAG_GPS_IMG_DIRECTION,
        ExifInterface.TAG_GPS_MAP_DATUM, ExifInterface.TAG_GPS_DEST_LATITUDE_REF, ExifInterface.TAG_GPS_DEST_LATITUDE,
        ExifInterface.TAG_GPS_DEST_LONGITUDE_REF, ExifInterface.TAG_GPS_DEST_LONGITUDE, ExifInterface.TAG_GPS_DEST_BEARING_REF,
        ExifInterface.TAG_GPS_DEST_BEARING, ExifInterface.TAG_GPS_DEST_DISTANCE_REF, ExifInterface.TAG_GPS_DEST_DISTANCE,
        ExifInterface.TAG_GPS_PROCESSING_METHOD, ExifInterface.TAG_GPS_AREA_INFORMATION, ExifInterface.TAG_GPS_DATESTAMP,
        ExifInterface.TAG_GPS_DIFFERENTIAL, ExifInterface.TAG_GPS_H_POSITIONING_ERROR,
    )

    /** Writes the copy into [dir] and returns its path; throws if it can't be cleaned. */
    fun stripLocation(path: String, dir: String, name: String): String {
        val src = File(path)
        val out = File(dir).apply { mkdirs() }
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        val mime = bounds.outMimeType ?: sniff(src) ?: throw IllegalArgumentException("unknown kind of file")
        return when (mime) {
            in rewritable -> {
                val copy = src.copyTo(File(out, name), overwrite = true)
                val exif = ExifInterface(copy)
                for (tag in gpsTags) exif.setAttribute(tag, null)
                // Edited photos can carry the location in XMP too.
                val xmp = exif.getAttribute(ExifInterface.TAG_XMP)
                if (xmp != null && (xmp.contains("GPS") || xmp.contains("Location", ignoreCase = true))) {
                    exif.setAttribute(ExifInterface.TAG_XMP, null)
                }
                exif.saveAttributes()
                if (ExifInterface(copy).latLong != null) throw IllegalStateException("location still there")
                copy.path
            }
            in noLocation -> src.copyTo(File(out, name), overwrite = true).path
            else -> asJpeg(src, out, File(name).nameWithoutExtension).path
        }
    }

    /** HEIC and others Android can't rewrite: sent as a new JPEG, with no details at all. */
    private fun asJpeg(src: File, out: File, base: String): File {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) throw IllegalArgumentException("can't convert this photo here")
        val bitmap = ImageDecoder.decodeBitmap(ImageDecoder.createSource(src)) { decoder, info, _ ->
            // Big photos (50 MP) are halved until under 25 MP, so they fit in memory.
            var w = info.size.width
            var h = info.size.height
            while (w.toLong() * h > 25_000_000L) { w /= 2; h /= 2 }
            decoder.setTargetSize(w, h)
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
        }
        val file = File(out, "$base.jpg")
        file.outputStream().use { bitmap.compress(Bitmap.CompressFormat.JPEG, 95, it) }
        bitmap.recycle()
        return file
    }

    private fun sniff(file: File): String? {
        val head = ByteArray(12)
        file.inputStream().use { if (it.read(head) < 12) return null }
        val brand = String(head, 4, 8, Charsets.ISO_8859_1)
        return if (brand.startsWith("ftyp")) "image/heif" else null
    }
}
