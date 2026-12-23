package com.example.nksim

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Person
import android.app.RemoteInput
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.util.Log

/** The "Reply" button of a chat's notification, and what a chat app does with the answer: it shows it in the chat. */
class ReplyReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val answer = RemoteInput.getResultsFromIntent(intent)?.getCharSequence(RESULT) ?: return
        val id = intent.getIntExtra("id", 42)
        Log.i("NKSimulator", "answered id=$id with '$answer'")
        ask(context, id, intent.getStringExtra("sender") ?: "Ayşe", intent.getLongExtra("time", 0), answer)
    }

    companion object {
        private const val RESULT = "answer"
        private const val QUESTION = "Kaçta geliyorsun?"

        /** Posts a question that can be answered from its notification, with the [answer] once there is one. */
        fun ask(context: Context, id: Int, sender: String, time: Long, answer: CharSequence? = null) {
            val style = Notification.MessagingStyle(Person.Builder().setName("Ben").build())
                .addMessage(QUESTION, time, Person.Builder().setName(sender).setKey(sender).build())
            if (answer != null) style.addMessage(answer, System.currentTimeMillis(), null as Person?)
            val intent = Intent(context, ReplyReceiver::class.java)
                .putExtra("id", id).putExtra("sender", sender).putExtra("time", time)
            // Mutable, or the answer could not be put into it.
            val mutable = if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0
            val pending = PendingIntent.getBroadcast(context, id, intent, PendingIntent.FLAG_UPDATE_CURRENT or mutable)
            val icon = Icon.createWithResource(context, android.R.drawable.ic_menu_send)
            context.getSystemService(NotificationManager::class.java).notify(
                id,
                Notification.Builder(context, MainActivity.CHANNEL_ID)
                    .setSmallIcon(android.R.drawable.sym_action_chat)
                    .setCategory(Notification.CATEGORY_MESSAGE)
                    .setStyle(style)
                    .setOnlyAlertOnce(answer != null)
                    .addAction(
                        Notification.Action.Builder(icon, "Yanıtla", pending)
                            .addRemoteInput(RemoteInput.Builder(RESULT).setLabel("Mesaj").build())
                            .build()
                    )
                    .build()
            )
        }
    }
}
