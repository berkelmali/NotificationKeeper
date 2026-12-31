package com.example.notification_keeper.data

import android.content.Context
import com.example.notification_keeper.data.database.AppDatabase
import org.json.JSONObject

/** What the user chose for one app alone, as the app reads it and a backup carries it. */
object AppChoices {
    /** Only the apps something was chosen for. */
    suspend fun of(context: Context): Map<String, Map<String, Any>> =
        AppDatabase.getDatabase(context).appPreferenceDao().getAll()
            .filter { it.titleOnly || it.retentionDays != null }
            .associate { app ->
                app.packageName to buildMap<String, Any> {
                    if (app.titleOnly) put("titleOnly", true)
                    app.retentionDays?.let { put("retentionDays", it) }
                }
            }

    suspend fun toJson(context: Context): JSONObject =
        JSONObject().apply { of(context).toSortedMap().forEach { (app, chosen) -> put(app, JSONObject(chosen)) } }
}
