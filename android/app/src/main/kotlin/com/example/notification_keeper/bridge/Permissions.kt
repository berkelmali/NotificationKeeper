package com.example.notification_keeper.bridge

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.ActivityCompat

/** What the phone that sends needs its owner's leave for, each on its own: the bridge works with any of them missing. */
enum class Permission(private vararg val names: String) {
    SMS(Manifest.permission.RECEIVE_SMS),
    CALLS(Manifest.permission.READ_PHONE_STATE, Manifest.permission.READ_CALL_LOG),
    CONTACTS(Manifest.permission.READ_CONTACTS),

    /** Not to be put to sleep: Android asks for this one in its own way. */
    BATTERY;

    fun isGranted(context: Context): Boolean =
        if (this == BATTERY) {
            context.getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(context.packageName)
        } else names.all { context.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }

    /** Android's own question. How it was answered shows when the app is in front again. */
    @SuppressLint("BatteryLife") // Being reached at any time is all that this is for.
    fun ask(activity: Activity) {
        if (this != BATTERY) return ActivityCompat.requestPermissions(activity, names, REQUEST)
        try {
            activity.startActivity(
                Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:${activity.packageName}"))
            )
        } catch (e: ActivityNotFoundException) {
            activity.startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        }
    }

    private companion object {
        const val REQUEST = 0x4e4b
    }
}
