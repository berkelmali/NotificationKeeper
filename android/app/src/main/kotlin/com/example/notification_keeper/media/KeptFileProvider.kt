package com.example.notification_keeper.media

import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import java.io.File

/**
 * Hands one kept photo or file to another app, when the user opens it there.
 * Nothing can be read that was not handed over this way.
 */
class KeptFileProvider : FileProvider() {
    companion object {
        fun open(context: Context, path: String, type: String?): Boolean {
            val uri = getUriForFile(context, "${context.packageName}.kept", File(path))
            val intent = Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, type ?: FileType.of(path))
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            return try {
                context.startActivity(intent)
                true
            } catch (e: ActivityNotFoundException) {
                false
            }
        }

        /**
         * Puts a copy where the phone's gallery or file manager finds it. False
         * before Android 10, where that takes a permission: it can be shared there.
         */
        fun saveCopy(context: Context, path: String, type: String, name: String?): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
            val (collection, folder) = when {
                type.startsWith("image/") -> MediaStore.Images.Media.EXTERNAL_CONTENT_URI to Environment.DIRECTORY_PICTURES
                type.startsWith("video/") -> MediaStore.Video.Media.EXTERNAL_CONTENT_URI to Environment.DIRECTORY_MOVIES
                type.startsWith("audio/") -> MediaStore.Audio.Media.EXTERNAL_CONTENT_URI to Environment.DIRECTORY_MUSIC
                else -> MediaStore.Downloads.EXTERNAL_CONTENT_URI to Environment.DIRECTORY_DOWNLOADS
            }
            val file = File(path)
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, name ?: file.name)
                put(MediaStore.MediaColumns.MIME_TYPE, type)
                put(MediaStore.MediaColumns.RELATIVE_PATH, "$folder/Notification Keeper")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val resolver = context.contentResolver
            val uri = resolver.insert(collection, values) ?: return false
            return try {
                resolver.openOutputStream(uri)!!.use { out -> file.inputStream().use { it.copyTo(out) } }
                resolver.update(uri, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
                true
            } catch (e: Exception) {
                resolver.delete(uri, null, null)
                false
            }
        }
    }
}
