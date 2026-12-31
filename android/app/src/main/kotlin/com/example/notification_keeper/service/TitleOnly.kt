package com.example.notification_keeper.service

import android.content.Context
import com.example.notification_keeper.apps.AppCatalog
import com.example.notification_keeper.data.entity.NotificationEntity

/**
 * What is kept of an app the user wants only the titles of: that something came,
 * from whom and when. What it says goes no further than the rules and keywords,
 * which look at it as it comes in; it is not stored, nor sent to a paired phone.
 */
object TitleOnly {
    fun of(context: Context, row: NotificationEntity): NotificationEntity {
        // A code in the title is kept with it, so it has to be one that is destroyed in time.
        val code = CodeExtractor.extract(row.title, null) ?: row.extractedCode?.takeIf { row.title.orEmpty().contains(it) }
        return row.copy(
            title = row.title?.takeIf { it.isNotBlank() } ?: AppCatalog(context).label(row.packageName) ?: row.packageName,
            content = null, subText = null, earlierText = null, isOtp = code != null, extractedCode = code,
        )
    }
}
