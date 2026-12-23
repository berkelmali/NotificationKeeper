package com.example.nksim

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Person
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import android.media.session.MediaSession
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * Headless driver for end-to-end tests of Notification Keeper. It behaves like a
 * messaging app: it posts MessagingStyle conversation notifications - including
 * photo messages whose image travels as message data behind a content URI, the
 * way WhatsApp and Telegram send them - and it can withdraw a notification the
 * way an "unsend / delete for everyone" does (an app-side cancel).
 *
 *   adb shell am start -n com.example.nksim/.MainActivity --es action photo
 *   adb shell am start -n com.example.nksim/.MainActivity --es action text --es text "Merhaba"
 *   adb shell am start -n com.example.nksim/.MainActivity --es action unsend
 *   adb shell am start -n com.example.nksim/.MainActivity --es action photo_unsend --ei delay_ms 3000
 *
 * Optional extras: --es sender "Ayşe" (default), --ei id 42 (notification id),
 * --ei delay_ms 3000 (before the second step of an action that has one).
 *
 * Every action, and what Notification Keeper should make of it, is in README.md.
 */
class MainActivity : Activity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        ensureChannel()

        val action = intent.getStringExtra("action") ?: "photo"
        val sender = intent.getStringExtra("sender") ?: "Ayşe"
        val id = intent.getIntExtra("id", 42)
        val delayMs = intent.getIntExtra("delay_ms", 3000).toLong()

        when (action) {
            "photo" -> { postPhoto(id, sender); finish() }
            "text" -> { postText(id, sender, intent.getStringExtra("text") ?: "Merhaba!"); finish() }
            "unsend" -> { unsend(id); finish() }
            // Stays alive (invisibly) long enough to withdraw it, like a sender
            // hitting "delete for everyone" a few seconds after sending.
            "photo_unsend" -> steps(delayMs, { postPhoto(id, sender) }, { unsend(id) })
            "emoji" -> { postEmoji(id, sender); finish() }
            "emoji_unsend" -> steps(delayMs, { postText(id, sender, "😂") }, { unsend(id) })
            "sticker_moving" -> { postSticker(id, sender, moving = true); finish() }
            "sticker_webp" -> { postSticker(id, sender); finish() }
            "photo_delayed_uri" -> photoThatLoadsLate(id, sender, delayMs)
            "multi_photo_burst" -> { postWordlessPhotoAndText(id, sender); finish() }
            "album" -> album(id, sender)
            "caption" -> captionedPhoto(id, sender, delayMs)
            "forwarded" -> { forwardedToTwoGroups(id, sender); finish() }
            "burst" -> burst(id, sender)
            "camera" -> doorCamera(id, delayMs)
            "group" -> groupChat(id, delayMs)
            "text_replace_delete" -> replacedByNotice(id, sender, delayMs)
            "middle_delete" -> deletedFromTheMiddle(id, sender, delayMs)
            "read_elsewhere" -> readElsewhere(id, sender, delayMs)
            "edit" -> edited(id, sender, delayMs, keepsTime = true)
            "edit_new_time" -> edited(id, sender, delayMs, keepsTime = false)
            "reply" -> answered(id, sender, delayMs)
            "ask" -> { ReplyReceiver.ask(this, id, sender, System.currentTimeMillis()); finish() }
            "progress" -> progressBar(id)
            "media" -> { postPlayer(id); finish() }
            "download" -> downloaded(id, sender, delayMs, intent.getStringExtra("kind") ?: "voice", deletes = false)
            "download_on_open" -> downloaded(id, sender, delayMs, "photo", deletes = false, opens = true)
            "download_delete" -> downloaded(id, sender, delayMs, intent.getStringExtra("kind") ?: "voice", deletes = true)
            "voice_attached" -> { postVoice(id, sender); finish() }
            else -> { Log.w(TAG, "unknown action '$action'"); finish() }
        }
    }

    /** Runs [actions] one after another, [delayMs] apart, then leaves. */
    private fun steps(delayMs: Long, vararg actions: () -> Unit) {
        val handler = Handler(Looper.getMainLooper())
        actions.forEachIndexed { i, action -> handler.postDelayed(action, i * delayMs) }
        handler.postDelayed({ finish() }, actions.size * delayMs)
    }

    private fun ensureChannel() {
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, "Chats", NotificationManager.IMPORTANCE_HIGH)
        )
    }

    private fun me() = Person.Builder().setName("Ben").build()

    private fun person(name: String) = Person.Builder().setName(name).setKey(name).build()

    private fun postPhoto(id: Int, sender: String) {
        val name = "photo_${System.currentTimeMillis()}.png"
        writeTestPhoto(File(ImageProvider.sharedDir(this), name))
        val uri = ImageProvider.uriFor(name)

        val message = Notification.MessagingStyle.Message("📷 Fotoğraf", System.currentTimeMillis(), person(sender))
            .setData("image/png", uri)

        post(id, sender, Notification.MessagingStyle(me()).addMessage(message))
        Log.i(TAG, "posted photo message id=$id uri=$uri")
    }

    private fun postText(id: Int, sender: String, text: String) {
        val message = Notification.MessagingStyle.Message(text, System.currentTimeMillis(), person(sender))
        post(id, sender, Notification.MessagingStyle(me()).addMessage(message))
        Log.i(TAG, "posted text message id=$id")
    }

    private fun message(text: CharSequence, time: Long, from: String) =
        Notification.MessagingStyle.Message(text, time, person(from))

    private fun chat(vararg messages: Notification.MessagingStyle.Message) =
        Notification.MessagingStyle(me()).also { style -> messages.forEach { style.addMessage(it) } }

    /** Joined emoji, a flag, a skin tone and a keycap: what breaks when text is cut by chars. */
    private fun postEmoji(id: Int, sender: String) {
        val now = System.currentTimeMillis()
        post(id, sender, chat(
            message("👨\u200D👩\u200D👧\u200D👦", now - 3000, sender),
            message("🇹🇷", now - 2000, sender),
            message("👋🏽1️⃣", now - 1000, sender),
            message("Harika 🎉🇹🇷👨\u200D👩\u200D👧\u200D👦", now, sender),
        ))
    }

    /** A see-through sticker, as WebP: round, with corners that must stay empty. */
    private fun postSticker(id: Int, sender: String, moving: Boolean = false) {
        val name = "sticker_${System.currentTimeMillis()}.webp"
        val file = File(ImageProvider.sharedDir(this), name)
        if (moving) assets.open("moving.webp").use { from -> file.outputStream().use { from.copyTo(it) } }
        else writeTestSticker(file)
        val sticker = message("💟 Bir çıkartma gönderdi", System.currentTimeMillis(), sender)
            .setData("image/webp", ImageProvider.uriFor(name))
        post(id, sender, chat(sticker))
    }

    /** The message comes at once, its photo only when it has loaded: same time, same text. */
    private fun photoThatLoadsLate(id: Int, sender: String, delayMs: Long) {
        val time = System.currentTimeMillis()
        val name = "photo_$time.png"
        steps(delayMs,
            { post(id, sender, chat(message("📷 Fotoğraf", time, sender))) },
            {
                writeTestPhoto(File(ImageProvider.sharedDir(this), name))
                val loaded = message("📷 Fotoğraf", time, sender).setData("image/png", ImageProvider.uriFor(name))
                post(id, sender, chat(loaded))
            })
    }

    /** A photo sent without a word, already followed by a text when the notification comes. */
    private fun postWordlessPhotoAndText(id: Int, sender: String) {
        val now = System.currentTimeMillis()
        val name = "photo_$now.png"
        writeTestPhoto(File(ImageProvider.sharedDir(this), name))
        val photo = message("", now - 1000, sender).setData("image/png", ImageProvider.uriFor(name))
        post(id, sender, chat(photo, message("Nasıl olmuş?", now, sender)))
    }

    /** Three photos sent at once: chat apps keep time in seconds, so all three have the same. */
    private fun album(id: Int, sender: String) {
        val second = System.currentTimeMillis() / 1000 * 1000
        val photos = (1..3).map { n ->
            val name = "album_${second}_$n.png"
            writeTestPhoto(File(ImageProvider.sharedDir(this), name), "$n")
            message("📷 Fotoğraf", second, sender).setData("image/png", ImageProvider.uriFor(name))
        }
        steps(250, *(1..3).map { n -> { post(id, sender, chat(*photos.take(n).toTypedArray())) } }.toTypedArray())
    }

    /** A photo with a caption as Telegram posts it: once loaded, the caption comes a second time. */
    private fun captionedPhoto(id: Int, sender: String, delayMs: Long) {
        val second = System.currentTimeMillis() / 1000 * 1000
        val name = "photo_$second.png"
        steps(delayMs,
            { post(id, sender, chat(message("🖼 Güzel çıkmış", second, sender))) },
            {
                writeTestPhoto(File(ImageProvider.sharedDir(this), name))
                val photo = message("🖼 Güzel çıkmış", second, sender).setData("image/png", ImageProvider.uriFor(name))
                post(id, sender, chat(photo, message("Güzel çıkmış", second, sender)))
            })
    }

    /** One text sent to two groups at once: the same words, writer and second. */
    private fun forwardedToTwoGroups(id: Int, sender: String) {
        val second = System.currentTimeMillis() / 1000 * 1000
        for ((i, group) in listOf("Aile", "İş").withIndex()) {
            post(id + i, group, chat(message("Yarın toplantı var", second, sender))
                .setConversationTitle(group)
                .setGroupConversation(true))
        }
    }

    /** Eight messages, the chat posted again for each without a pause in between. */
    private fun burst(id: Int, sender: String) {
        val now = System.currentTimeMillis()
        val messages = (1..8).map { message("Seri $it", now - 8000 + it * 1000, sender) }
        for (n in 1..8) post(id, sender, chat(*messages.take(n).toTypedArray()))
        // Android drops some posts of a burst; an app's next update has them all.
        steps(1500, {}, { post(id, sender, chat(*messages.toTypedArray())) })
    }

    /** Two events in the same words, each with a picture of its own. */
    private fun doorCamera(id: Int, delayMs: Long) = steps(delayMs, *listOf("A", "B").map { label ->
        {
            val picture = File(cacheDir, "camera_$label.png")
            writeTestPhoto(picture, label)
            notify(id, Notification.Builder(this, CHANNEL_ID)
                .setSmallIcon(android.R.drawable.ic_menu_camera)
                .setContentTitle("Kapı")
                .setContentText("Hareket algılandı")
                .setStyle(Notification.BigPictureStyle().bigPicture(BitmapFactory.decodeFile(picture.path)))
                .build())
            Log.i(TAG, "posted camera event $label id=$id")
            Unit
        }
    }.toTypedArray())

    /** One group, posted again as each message arrives, with the unread count in its title. */
    private fun groupChat(id: Int, delayMs: Long) {
        val now = System.currentTimeMillis()
        val messages = listOf(
            message("Neredesiniz?", now, "Annem"),
            message("Yoldayız", now + 1000, "Babam"),
            message("Tamam, yemek hazır", now + 2000, "Annem"),
        )
        steps(delayMs, *messages.indices.map { i ->
            {
                val count = if (i == 0) "" else " (${i + 1} mesaj)"
                post(id, "Aile", chat(*messages.take(i + 1).toTypedArray())
                    .setConversationTitle("Aile$count")
                    .setGroupConversation(true))
            }
        }.toTypedArray())
    }

    /** "Delete for everyone" as WhatsApp shows it: the text gives way to a notice. */
    private fun replacedByNotice(id: Int, sender: String, delayMs: Long) {
        val time = System.currentTimeMillis()
        steps(delayMs,
            { post(id, sender, chat(message("Bunu görmemen lazımdı", time, sender))) },
            { post(id, sender, chat(message("Bu mesaj silindi", time, sender))) })
    }

    /** "Delete for everyone" as Telegram shows it: the chat comes back without the message. */
    private fun deletedFromTheMiddle(id: Int, sender: String, delayMs: Long) {
        val now = System.currentTimeMillis()
        val first = message("Birinci", now - 2000, sender)
        val second = message("İkinci, silinecek", now - 1000, sender)
        val third = message("Üçüncü", now, sender)
        steps(delayMs,
            { post(id, sender, chat(first, second, third)) },
            { post(id, sender, chat(first, third)) })
    }

    /** Read on another device: messages leave from the top, then all at once. Nothing was deleted. */
    private fun readElsewhere(id: Int, sender: String, delayMs: Long) {
        val now = System.currentTimeMillis()
        val messages = listOf("Okundu 1", "Okundu 2", "Okundu 3", "Okundu 4")
            .mapIndexed { i, text -> message(text, now - 4000 + i * 1000, sender) }
        steps(delayMs,
            { post(id, sender, chat(*messages.toTypedArray())) },
            { post(id, sender, chat(*messages.drop(2).toTypedArray())) },
            { unsend(id) })
    }

    /**
     * A message the sender corrects. Telegram leaves its time alone. Signal goes
     * from when it was sent to when its first version reached the phone.
     */
    private fun edited(id: Int, sender: String, delayMs: Long, keepsTime: Boolean) {
        val reached = System.currentTimeMillis()
        val sent = reached - 1500
        val first = message("Yarın geliyor musun?", sent - 2000, sender)
        steps(delayMs,
            { post(id, sender, chat(first, message("Saat 8'de", sent, sender))) },
            { post(id, sender, chat(first, message("Saat 9'da", if (keepsTime) sent else reached, sender))) })
    }

    /** The phone's owner answers in the notification: chat apps post that without a sender. */
    private fun answered(id: Int, sender: String, delayMs: Long) {
        val now = System.currentTimeMillis()
        val question = message("Ekmek alır mısın?", now, sender)
        steps(delayMs,
            { post(id, sender, chat(question)) },
            {
                val answer = Notification.MessagingStyle.Message("Alırım", System.currentTimeMillis(), null as Person?)
                post(id, sender, chat(question, answer))
            })
    }

    /** A download that is posted again for every tenth. */
    private fun progressBar(id: Int) {
        steps(400, *(0..10).map { tenth ->
            {
                notify(id, Notification.Builder(this, CHANNEL_ID)
                    .setSmallIcon(android.R.drawable.stat_sys_download)
                    .setContentTitle("film.mp4")
                    .setContentText("%${tenth * 10} · ${tenth * 12} MB")
                    .setProgress(100, tenth * 10, false)
                    .build())
            }
        }.toTypedArray())
    }

    /** A paused player: no longer ongoing, so it could pass for a notification worth keeping. */
    private fun postPlayer(id: Int) {
        val session = MediaSession(this, "nksim")
        notify(id, Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_media_pause)
            .setContentTitle("Bir şarkı")
            .setContentText("Bir sanatçı")
            .setStyle(Notification.MediaStyle().setMediaSession(session.sessionToken))
            .build())
    }

    /**
     * What a chat app downloads on its own, [delayMs] after the notification that
     * tells of it: in WhatsApp's folders, below this app's own media folder. When
     * the sender [deletes] it, the file goes and a notice takes the message's place.
     */
    private fun downloaded(id: Int, sender: String, delayMs: Long, kind: String, deletes: Boolean, opens: Boolean = false) {
        val now = System.currentTimeMillis()
        val media = File(externalMediaDirs.first(), "WhatsApp/Media")
        val (text, file) = when (kind) {
            "document" -> "📄 Fatura $now.txt (1 sayfa)" to File(media, "WhatsApp Documents/Fatura $now.txt")
            "photo" -> "📷 Fotoğraf" to File(media, "WhatsApp Images/IMG-$now.png")
            else -> "🎤 Sesli mesaj (0:03)" to File(media, "WhatsApp Voice Notes/202652/PTT-$now.wav")
        }
        val steps = mutableListOf<() -> Unit>({ post(id, sender, chat(message(text, now, sender))) })
        // Reading a chat takes its notification away, like deleting its message.
        if (opens) steps += { unsend(id) }
        steps += listOf<() -> Unit>(
            {
                file.parentFile!!.mkdirs()
                when (kind) {
                    "document" -> file.writeText("Toplam: 1.250,00 TL")
                    "photo" -> writeTestPhoto(file)
                    else -> writeTone(file)
                }
                Log.i(TAG, "downloaded $file")
            },
        )
        if (deletes) steps += listOf({}, {
            file.delete()
            post(id, sender, chat(message("Bu mesaj silindi", now, sender)))
            Log.i(TAG, "deleted $file")
        })
        steps(delayMs, *steps.toTypedArray())
    }

    /** A voice message that is attached to its notification, as Android allows and few apps do. */
    private fun postVoice(id: Int, sender: String) {
        val name = "voice_${System.currentTimeMillis()}.wav"
        writeTone(File(ImageProvider.sharedDir(this), name))
        val voice = message("🎤 Sesli mesaj", System.currentTimeMillis(), sender)
            .setData("audio/x-wav", ImageProvider.uriFor(name))
        post(id, sender, chat(voice))
    }

    /** Three seconds of a quiet tone, as a WAV file. */
    private fun writeTone(file: File) {
        val rate = 8000
        val samples = ShortArray(rate * 3) { (Math.sin(it * 2 * Math.PI * 440 / rate) * 6000).toInt().toShort() }
        val data = ByteBuffer.allocate(44 + samples.size * 2).order(ByteOrder.LITTLE_ENDIAN)
        data.put("RIFF".toByteArray()).putInt(36 + samples.size * 2).put("WAVEfmt ".toByteArray())
            .putInt(16).putShort(1).putShort(1).putInt(rate).putInt(rate * 2).putShort(2).putShort(16)
            .put("data".toByteArray()).putInt(samples.size * 2)
        samples.forEach { data.putShort(it) }
        file.writeBytes(data.array())
    }

    private fun notify(id: Int, notification: Notification) =
        getSystemService(NotificationManager::class.java).notify(id, notification)

    private fun post(id: Int, sender: String, style: Notification.MessagingStyle) {
        val notification = Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.sym_action_chat)
            .setContentTitle(sender)
            .setCategory(Notification.CATEGORY_MESSAGE)
            .setStyle(style)
            .build()
        notify(id, notification)
        Log.i(TAG, "posted chat id=$id with ${style.messages.size} message(s)")
    }

    private fun unsend(id: Int) {
        // An app cancelling its own notification arrives at listeners as
        // REASON_APP_CANCEL - the signal Notification Keeper's Recall Radar keys on.
        getSystemService(NotificationManager::class.java).cancel(id)
        Log.i(TAG, "withdrew notification id=$id")
    }

    /** A recognisable test image: teal-to-indigo gradient with a white [mark]. */
    private fun writeTestPhoto(file: File, mark: String = "NK") {
        val w = 640
        val h = 480
        val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val bg = Paint().apply {
            shader = LinearGradient(0f, 0f, w.toFloat(), h.toFloat(),
                Color.rgb(20, 184, 166), Color.rgb(79, 70, 229), Shader.TileMode.CLAMP)
        }
        canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), bg)
        val text = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            textSize = 180f
            isFakeBoldText = true
            textAlign = Paint.Align.CENTER
        }
        canvas.drawText(mark, w / 2f, h / 2f + 60f, text)
        FileOutputStream(file).use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    /** A round yellow face on nothing. Its edges show whether a sticker gets cropped. */
    private fun writeTestSticker(file: File) {
        val size = 512
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        paint.color = Color.rgb(250, 204, 21)
        canvas.drawCircle(size / 2f, size / 2f, size / 2f - 4, paint)
        paint.color = Color.rgb(66, 32, 6)
        canvas.drawCircle(size * 0.34f, size * 0.4f, 34f, paint)
        canvas.drawCircle(size * 0.66f, size * 0.4f, 34f, paint)
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = 26f
        canvas.drawArc(size * 0.26f, size * 0.3f, size * 0.74f, size * 0.78f, 20f, 140f, false, paint)
        @Suppress("DEPRECATION")
        val webp = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) Bitmap.CompressFormat.WEBP_LOSSLESS
        else Bitmap.CompressFormat.WEBP
        FileOutputStream(file).use { bitmap.compress(webp, 100, it) }
    }

    companion object {
        private const val TAG = "NKSimulator"
        internal const val CHANNEL_ID = "chats"
    }
}
