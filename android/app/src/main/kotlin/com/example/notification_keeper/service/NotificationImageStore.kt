package com.example.notification_keeper.service

import android.app.Notification
import android.content.ContentResolver
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.ImageDecoder
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.Log
import androidx.annotation.RequiresApi
import com.example.notification_keeper.media.FileStore
import com.example.notification_keeper.media.MovingPicture
import java.io.File
import java.io.ByteArrayOutputStream
import java.io.FileOutputStream
import java.io.InputStream
import java.nio.ByteBuffer
import java.util.UUID
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * Photo vault: keeps a private copy of the picture a notification carries, so it
 * stays viewable in the archive after the sender deletes the message.
 *
 * Apps put pictures in one of three places, and this reads all of them:
 *
 *  1. **Messaging data URI** - WhatsApp, Telegram, Signal and most chat apps
 *     attach a photo to the newest MessagingStyle message as `type` + `uri`,
 *     where the URI points into the sender app's own (non-exported) provider.
 *     Android grants notification listeners temporary read access to such URIs
 *     while the notification is showing, and revokes it the moment the
 *     notification is withdrawn - which is exactly what "delete for everyone"
 *     does. The copy therefore has to happen at post time; there is no later.
 *  2. **`EXTRA_PICTURE_ICON`** - BigPictureStyle as most apps build it on
 *     Android 12+, where the picture is an [Icon] rather than a [Bitmap].
 *  3. **`EXTRA_PICTURE`** - BigPictureStyle with a plain bitmap (older apps).
 *
 * Every picture is decoded and re-encoded rather than copied byte for byte. That
 * bounds storage (long edge capped at [MAX_DIMENSION]), applies the photo's
 * rotation, and drops embedded metadata such as GPS coordinates - a stored copy
 * of someone else's photo should not also keep where it was taken. Stickers and
 * GIFs that move are the exception (see [MovingPicture]).
 */
class NotificationImageStore(private val context: Context) {

    private val dir: File
        get() = File(context.filesDir, DIR_NAME).apply { if (!exists()) mkdirs() }

    /** Returns the absolute path of the stored copy, or null if there was no picture. */
    fun capture(notification: Notification, lastMessage: Bundle?): String? {
        captureMessagePhoto(lastMessage)?.let { return it }

        val extras = notification.extras
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            @Suppress("DEPRECATION")
            val icon = extras.getParcelable<Icon>(Notification.EXTRA_PICTURE_ICON)
            icon?.takeIf(::isTheirs)?.loadDrawable(context)?.let(::drawableToBitmap)?.let { return save(it) }
        }

        @Suppress("DEPRECATION")
        (extras.get(Notification.EXTRA_PICTURE) as? Bitmap)?.let { return save(it) }

        return null
    }

    /** Whether this one chat message comes with a photo or a sticker. */
    fun isPicture(message: Bundle): Boolean {
        if (message.getString(KEY_DATA_TYPE)?.startsWith("image/") != true) return false
        @Suppress("DEPRECATION")
        return message.getParcelable<Uri>(KEY_DATA_URI) != null
    }

    /** Where the file of this one chat message is, when it is not a picture: a voice message, a video. */
    fun fileOf(message: Bundle): Pair<Uri, String>? {
        val type = message.getString(KEY_DATA_TYPE)?.takeIf { "/" in it && !it.startsWith("image/") } ?: return null
        return addressIn(message)?.let { it to type }
    }

    /** What this one chat message comes with, if it is the other app's to give. */
    private fun addressIn(message: Bundle): Uri? {
        @Suppress("DEPRECATION")
        return message.getParcelable<Uri>(KEY_DATA_URI)?.takeIf(::isTheirs)
    }

    private fun isTheirs(icon: Icon): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.P ||
            icon.type != Icon.TYPE_URI && icon.type != Icon.TYPE_URI_ADAPTIVE_BITMAP || isTheirs(icon.uri)

    /**
     * An address is opened as this app, whoever wrote it into a notification. So
     * a path, or this app's own provider, would lead to the archive itself: only
     * what another app hands over through a provider is read.
     */
    private fun isTheirs(uri: Uri): Boolean {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) return false
        // "0@" in front of it would say which user of the phone is meant.
        val authority = uri.authority?.substringAfterLast('@') ?: return false
        return context.packageManager.resolveContentProvider(authority, 0)?.packageName != context.packageName
    }

    /**
     * Whether the notification itself shows a picture (BigPictureStyle). The
     * extras are there but null while an app is still loading the picture.
     */
    @Suppress("DEPRECATION")
    fun hasPicture(notification: Notification): Boolean {
        val extras = notification.extras
        if (extras.get(Notification.EXTRA_PICTURE) != null) return true
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            extras.get(Notification.EXTRA_PICTURE_ICON) != null
    }

    /**
     * Only the photo attached to this one chat message, if any: for the earlier
     * messages of a chat notification, which must not each get the newest one's
     * picture.
     */
    fun captureMessagePhoto(message: Bundle?): String? {
        if (message == null || !isPicture(message)) return null
        val type = message.getString(KEY_DATA_TYPE)
        val uri = addressIn(message) ?: return null

        Log.d(TAG, "Reading message photo $uri ($type)")
        return try {
            (keepMoving(uri, type) ?: decodeUri(uri)?.let(::save))?.also { Log.d(TAG, "Kept message photo as $it") }
        } catch (e: SecurityException) {
            // The platform did not grant us this URI (or already revoked it).
            Log.w(TAG, "No read grant for message photo $uri: ${e.message}")
            null
        } catch (e: Exception) {
            Log.w(TAG, "Could not read message photo $uri", e)
            null
        }
    }

    /** Keeps the picture at [uri] as it is, if it moves. */
    private fun keepMoving(uri: Uri, type: String?): String? {
        if (type == "image/jpeg" || type == "image/png") return null
        val bytes = context.contentResolver.openInputStream(uri)?.use { input ->
            val start = ByteArrayOutputStream()
            val buffer = ByteArray(64 * 1024)
            while (start.size() <= MovingPicture.MAX_BYTES) {
                val read = input.read(buffer)
                if (read < 0) break
                start.write(buffer, 0, read)
            }
            start.toByteArray()
        } ?: return null
        return keepMoving(bytes)
    }

    private fun keepMoving(picture: ByteArray): String? {
        val moving = MovingPicture.of(picture) ?: return null
        // A moving WebP is a sticker, and shown whole like one.
        val end = if (moving.extension == "webp") "$CUTOUT.webp" else ".${moving.extension}"
        val file = File(dir, "${UUID.randomUUID()}$end")
        return try {
            file.writeBytes(moving.bytes)
            file.absolutePath
        } catch (e: Exception) {
            Log.e(TAG, "Failed to save a moving picture", e)
            file.delete()
            null
        }
    }

    /** Keeps a picture that a chat app downloaded, like one from a notification. */
    fun keep(picture: InputStream): String? = asFile(picture) { file ->
        val small = if (file.length() <= MovingPicture.MAX_BYTES) file.readBytes() else null
        small?.let(::keepMoving) ?: if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val source = small?.let { ImageDecoder.createSource(ByteBuffer.wrap(it)) } ?: ImageDecoder.createSource(file)
            keep(decode(source))
        } else decodeUri(Uri.fromFile(file))?.let(::keep)
    }

    fun keep(picture: Bitmap): String? = save(picture)

    /** A small copy to choose by, which is not stored. */
    fun preview(picture: InputStream): ByteArray? = asFile(picture) { file ->
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        val options = BitmapFactory.Options().apply {
            inSampleSize = sampleSizeFor(bounds.outWidth, bounds.outHeight, PREVIEW_DIMENSION)
        }
        BitmapFactory.decodeFile(file.path, options)?.let { small ->
            ByteArrayOutputStream().also { small.compress(Bitmap.CompressFormat.PNG, 100, it) }.toByteArray()
        }
    }

    /**
     * Reads a downloaded picture by way of a file that is gone afterwards: it can
     * be larger than the memory this app gets. Null when it cannot be read.
     */
    private fun <T> asFile(picture: InputStream, read: (File) -> T?): T? {
        var file: File? = null
        return try {
            file = File.createTempFile("picture", null, context.cacheDir)
            FileStore.copy(picture, file, MAX_PICTURE_BYTES)
            read(file)
        } catch (e: Exception) {
            Log.w(TAG, "Could not read a downloaded photo: ${e.message}")
            null
        } catch (e: OutOfMemoryError) {
            // Few bytes can be a picture of any size.
            Log.w(TAG, "A downloaded photo is too large: ${e.message}")
            null
        } finally {
            file?.delete()
        }
    }

    @RequiresApi(Build.VERSION_CODES.P)
    private fun decode(source: ImageDecoder.Source): Bitmap = ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
        val (w, h) = info.size.width to info.size.height
        val scale = MAX_DIMENSION.toFloat() / max(w, h)
        if (scale < 1f) decoder.setTargetSize((w * scale).roundToInt(), (h * scale).roundToInt())
        decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
    }

    private fun decodeUri(uri: Uri): Bitmap? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            // ImageDecoder applies EXIF orientation and decodes HEIF/WebP too.
            return decode(ImageDecoder.createSource(context.contentResolver, uri))
        }

        val resolver = context.contentResolver
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) } ?: return null
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        val options = BitmapFactory.Options().apply {
            inSampleSize = sampleSizeFor(bounds.outWidth, bounds.outHeight)
        }
        return resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, options) }
    }

    private fun drawableToBitmap(drawable: Drawable): Bitmap? {
        if (drawable is BitmapDrawable) drawable.bitmap?.let { return it }
        val w = drawable.intrinsicWidth
        val h = drawable.intrinsicHeight
        if (w <= 0 || h <= 0) return null
        val scale = minOf(1f, MAX_DIMENSION.toFloat() / max(w, h))
        val bitmap = Bitmap.createBitmap(
            (w * scale).roundToInt().coerceAtLeast(1),
            (h * scale).roundToInt().coerceAtLeast(1),
            Bitmap.Config.ARGB_8888
        )
        drawable.setBounds(0, 0, bitmap.width, bitmap.height)
        drawable.draw(Canvas(bitmap))
        return bitmap
    }

    private fun save(source: Bitmap): String? {
        return try {
            val bitmap = downscale(source)
            // Keep transparency when the picture uses it, as stickers do;
            // everything else is a photo and JPEG is the right trade-off.
            val png = isSeeThrough(bitmap)
            val file = File(dir, "${UUID.randomUUID()}${if (png) SEE_THROUGH else ".jpg"}")
            FileOutputStream(file).use { out ->
                bitmap.compress(
                    if (png) Bitmap.CompressFormat.PNG else Bitmap.CompressFormat.JPEG,
                    if (png) 100 else JPEG_QUALITY,
                    out
                )
            }
            file.absolutePath
        } catch (e: Exception) {
            Log.e(TAG, "Failed to save notification image", e)
            null
        }
    }

    /**
     * Whether anything shows through [bitmap], like the corners of a sticker. A
     * picture can have room for transparency and not use it - many PNGs, and
     * what an app drew itself. Kept as PNG, such a photo would take several
     * times the space and be shown as a sticker.
     */
    private fun isSeeThrough(bitmap: Bitmap): Boolean {
        if (!bitmap.hasAlpha()) return false
        // The pixels of a picture that lives in graphics memory cannot be read.
        val readable =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && bitmap.config == Bitmap.Config.HARDWARE) {
                bitmap.copy(Bitmap.Config.ARGB_8888, false) ?: return true
            } else bitmap
        val row = IntArray(readable.width)
        for (y in 0 until readable.height) {
            readable.getPixels(row, 0, row.size, 0, y, row.size, 1)
            if (row.any { it ushr 24 < NEARLY_OPAQUE }) return true
        }
        return false
    }

    private fun downscale(bitmap: Bitmap): Bitmap {
        val longEdge = max(bitmap.width, bitmap.height)
        if (longEdge <= MAX_DIMENSION) return bitmap
        val scale = MAX_DIMENSION.toFloat() / longEdge
        return Bitmap.createScaledBitmap(
            bitmap,
            (bitmap.width * scale).roundToInt().coerceAtLeast(1),
            (bitmap.height * scale).roundToInt().coerceAtLeast(1),
            true
        )
    }

    /** Count and total size of stored photos, for the storage line in Settings. */
    fun stats(): Pair<Int, Long> {
        val files = dir.listFiles()?.filter { it.isFile } ?: emptyList()
        return files.size to files.sumOf { it.length() }
    }

    /** Deletes a stored photo that no row ended up pointing to. */
    fun delete(path: String) {
        runCatching { File(path).delete() }
    }

    /** Deletes every stored photo file. Callers clear the imagePath columns. */
    fun deleteAll() {
        dir.listFiles()?.forEach { runCatching { it.delete() } }
    }

    companion object {
        private const val TAG = "NotificationImageStore"
        const val DIR_NAME = "notification_images"

        /** Long edge of a stored photo. Sharp on a phone screen, ~200-500 KB as JPEG. */
        const val MAX_DIMENSION = 1600
        private const val JPEG_QUALITY = 85
        private const val PREVIEW_DIMENSION = 240

        /** A photo takes a few MB, an uncompressed one some tens. */
        private const val MAX_PICTURE_BYTES = 50L * 1024 * 1024

        /**
         * How the name of a see-through picture ends: the app shows those whole,
         * as stickers (hasSeeThroughImage in notification_model.dart). Not just
         * ".png", because before 2.0.6 some photos were kept as PNG too.
         */
        private const val CUTOUT = "-cutout"
        private const val SEE_THROUGH = "$CUTOUT.png"

        /** Scaling a picture can take a point or two off a pixel's 255. */
        private const val NEARLY_OPAQUE = 250

        // Notification.MessagingStyle.Message bundle keys (KEY_DATA_MIME_TYPE / KEY_DATA_URI).
        private const val KEY_DATA_TYPE = "type"
        private const val KEY_DATA_URI = "uri"

        fun sampleSizeFor(width: Int, height: Int, maxDimension: Int = MAX_DIMENSION): Int {
            var sample = 1
            while (max(width, height) / (sample * 2) >= maxDimension) sample *= 2
            return sample
        }
    }
}
