package com.example.notification_keeper.media

/**
 * What a chat message brought besides text. A chat app says so with an emoji in
 * front ("🎤 Voice message (0:05)", "📄 invoice.pdf"), in every language; the
 * file itself is seldom part of the notification.
 */
enum class MediaKind(private vararg val marks: String) {
    PHOTO("📷", "📸", "🖼"),
    STICKER("💟"),
    VIDEO("🎥", "📹", "🎬", "📽", "👾"),
    VOICE("🎤", "🎙"),
    AUDIO("🎵", "🎧", "🎶"),
    DOCUMENT("📄", "📎", "📃", "📁");

    /** Whether a file called [name] can be what this kind of message brought. */
    fun fits(name: String): Boolean = when (this) {
        PHOTO -> FileType.of(name).startsWith("image/")
        STICKER -> FileType.of(name) == "image/webp"
        VIDEO -> FileType.of(name).let { it.startsWith("video/") || it == "image/gif" }
        VOICE, AUDIO -> FileType.of(name).startsWith("audio/")
        DOCUMENT -> true
    }

    companion object {
        fun of(text: String?): MediaKind? {
            val start = text?.trimStart() ?: return null
            return entries.firstOrNull { kind -> kind.marks.any { start.startsWith(it) } }
        }
    }
}

/**
 * The type of a file by its name. Android's own table lacks ".opus", which is
 * what voice messages are.
 */
object FileType {
    private val types = mapOf(
        "jpg" to "image/jpeg", "jpeg" to "image/jpeg", "png" to "image/png", "webp" to "image/webp",
        "heic" to "image/heic", "heif" to "image/heif", "gif" to "image/gif",
        "mp4" to "video/mp4", "3gp" to "video/3gpp", "mkv" to "video/x-matroska", "webm" to "video/webm",
        "mov" to "video/quicktime",
        "opus" to "audio/ogg", "ogg" to "audio/ogg", "oga" to "audio/ogg", "m4a" to "audio/mp4", "mp3" to "audio/mpeg",
        "aac" to "audio/aac", "amr" to "audio/amr", "wav" to "audio/x-wav",
        "pdf" to "application/pdf", "zip" to "application/zip", "txt" to "text/plain", "csv" to "text/csv",
        "vcf" to "text/x-vcard", "apk" to "application/vnd.android.package-archive",
        "doc" to "application/msword", "xls" to "application/vnd.ms-excel", "ppt" to "application/vnd.ms-powerpoint",
        "docx" to "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        "xlsx" to "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        "pptx" to "application/vnd.openxmlformats-officedocument.presentationml.presentation",
    )

    const val UNKNOWN = "application/octet-stream"

    fun of(name: String): String = types[name.substringAfterLast('.', "").lowercase()] ?: UNKNOWN

    /** How a file of this [type] ends. */
    fun extension(type: String): String = types.entries.firstOrNull { it.value == type }?.key ?: "bin"
}
