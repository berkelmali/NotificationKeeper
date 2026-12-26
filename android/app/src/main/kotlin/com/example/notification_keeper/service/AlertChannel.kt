package com.example.notification_keeper.service

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ContentResolver
import android.content.Context
import android.graphics.drawable.Icon
import android.media.AudioAttributes
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.annotation.RawRes
import androidx.annotation.RequiresApi
import androidx.annotation.StringRes
import androidx.core.app.NotificationCompat
import com.example.notification_keeper.app.R

/**
 * The app's logo: its shape on the left, where Android paints everything in one
 * colour, and the logo as it is on the right.
 */
fun NotificationCompat.Builder.setLogo(context: Context): NotificationCompat.Builder =
    setSmallIcon(R.drawable.ic_notification).setLargeIcon(Icon.createWithResource(context, R.mipmap.ic_launcher))

/**
 * What the app has to say for itself, each with a sound that tells what it is
 * before the phone is out of the pocket. In Android's settings every one can be
 * given another sound, or none.
 *
 * Android never lets an app change the sound of a channel that is there. These
 * take the place of the [before] ones, which rang like any other app, and go on
 * as the owner had set those.
 */
enum class AlertChannel(
    val id: String,
    @StringRes private val label: Int,
    @RawRes private val sound: Int,
    private val before: String,
    private val importance: Int = NotificationManager.IMPORTANCE_HIGH,
) {
    CODES("codes", R.string.alert_codes_channel, R.raw.chime_code, "instant_alerts"),
    ALERTS("alerts", R.string.alert_channel_name, R.raw.chime_note, "instant_alerts"),
    REMINDERS("reminders_2", R.string.reminder_channel, R.raw.chime_note, "reminders"),
    DIGEST("digest_2", R.string.digest_channel, R.raw.chime_note, "digest", NotificationManager.IMPORTANCE_DEFAULT),
    BRIDGE_CODES("bridge_codes", R.string.bridge_codes_channel, R.raw.chime_code, "bridge"),
    BRIDGE_CALLS("bridge_calls", R.string.bridge_calls_channel, R.raw.chime_call, "bridge"),
    BRIDGE("bridge_other", R.string.bridge_channel, R.raw.chime_note, "bridge");

    /** Makes sure that Android knows of it: from then on it is in the settings, to be changed there. */
    fun prepare(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        val old = manager.getNotificationChannel(before)
        // Together, or the first would take away what the next one is to go by.
        val due = if (old == null) listOf(this) else entries.filter { it.before == before }
        for (channel in due) manager.createNotificationChannel(channel.make(context, old))
        if (old != null) manager.deleteNotificationChannel(before)
    }

    /** Starts a notification that sounds like this. */
    fun builder(context: Context): NotificationCompat.Builder {
        prepare(context)
        val stream = if (this == BRIDGE_CALLS) AudioManager.STREAM_RING else AudioManager.STREAM_NOTIFICATION
        return NotificationCompat.Builder(context, id)
            .setLogo(context)
            // For Android 7, which knows no channels.
            .setSound(uri(context), stream)
            // Android 16 gathers an app's alerts by itself, and then every one that comes
            // while an earlier one is still in the shade makes no sound. Not those of a group.
            .setGroup(if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) id else null)
    }

    /** By its name: the number of a resource may be another one after an update. */
    private fun uri(context: Context): Uri = Uri.Builder().scheme(ContentResolver.SCHEME_ANDROID_RESOURCE)
        .authority(context.packageName).appendPath("raw").appendPath(context.resources.getResourceEntryName(sound)).build()

    @RequiresApi(Build.VERSION_CODES.O)
    private fun make(context: Context, old: NotificationChannel?) =
        // For one that is there already this only brings its name into the phone's language.
        NotificationChannel(id, context.getString(label), old?.importance ?: importance).apply {
            val usage = if (this@AlertChannel == BRIDGE_CALLS) AudioAttributes.USAGE_NOTIFICATION_RINGTONE else AudioAttributes.USAGE_NOTIFICATION
            setSound(
                uri(context),
                AudioAttributes.Builder().setUsage(usage).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
            )
            if (this@AlertChannel == BRIDGE_CALLS) {
                enableVibration(true)
                vibrationPattern = RINGING
            }
            if (this@AlertChannel == ALERTS) description = context.getString(R.string.alert_channel_description)
            if (old == null) return@apply
            // The owner picked a sound, or none at all: it stays.
            if (old.sound != Settings.System.DEFAULT_NOTIFICATION_URI) setSound(old.sound, old.audioAttributes)
            if (old.shouldVibrate()) enableVibration(true)
            setShowBadge(old.canShowBadge())
            lockscreenVisibility = old.lockscreenVisibility
        }

    private companion object {
        /** As a phone does, for as long as it rings. */
        val RINGING = longArrayOf(0, 500, 250, 500, 1_550)
    }
}
