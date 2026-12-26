package com.example.notification_keeper.service

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.widget.Toast
import com.example.notification_keeper.app.MainActivity
import com.example.notification_keeper.app.R
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

/**
 * "Copy last code" in Quick Settings. A phone that is locked asks to be unlocked
 * first, and with the vault on the tile opens the app, which asks for the PIN.
 */
class CodeTileService : TileService() {
    private val scope = CoroutineScope(Dispatchers.Main)

    override fun onStartListening() {
        qsTile?.apply {
            state = Tile.STATE_INACTIVE
            label = getString(R.string.tile_code)
            updateTile()
        }
    }

    override fun onClick() {
        if (isLocked) unlockAndRun(::copy) else copy()
    }

    private fun copy() {
        if (LastCode.isLocked(this)) return openApp()
        scope.launch {
            val copied = LastCode.copy(applicationContext)
            // Android 13+ shows on its own that something was copied.
            if (!copied || Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                Toast.makeText(applicationContext, if (copied) R.string.code_copied else R.string.code_none, Toast.LENGTH_SHORT).show()
            }
        }
    }

    @SuppressLint("StartActivityAndCollapseDeprecated")
    private fun openApp() {
        val intent = Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startActivityAndCollapse(PendingIntent.getActivity(this, 0, intent, PendingIntent.FLAG_IMMUTABLE))
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }
}
