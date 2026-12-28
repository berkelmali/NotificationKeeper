package com.example.notification_keeper.media

import java.io.ByteArrayOutputStream

/**
 * Stickers and GIFs that move. Decoding one and writing it again, as is done
 * with photos, leaves its first frame, so these are kept as they came. Only what
 * is said about the picture inside the file (EXIF, XMP) is left out.
 *
 * Plain Kotlin, so it is unit-tested without a device.
 */
object MovingPicture {
    /** A chat app's own stickers are well under 1 MB. A larger one is kept as a still. */
    const val MAX_BYTES = 4 * 1024 * 1024

    /** What is to be kept, and how the file's name ends. */
    class Kept(val bytes: ByteArray, val extension: String)

    /** Null for anything that does not move. */
    fun of(picture: ByteArray): Kept? = when {
        picture.size > MAX_BYTES -> null
        isMovingWebp(picture) -> webpWithoutNotes(picture)?.let { Kept(it, "webp") }
        // What makes a GIF play more than once; a still one has no use for it.
        starts(picture, "GIF89a") && indexOf(picture, "NETSCAPE2.0") in 0..MAX_GIF_HEADER -> Kept(picture, "gif")
        else -> null
    }

    /** The largest colour table, and what stands before it. */
    private const val MAX_GIF_HEADER = 1024

    private const val ANIMATION = 0x02
    private const val XMP = 0x04
    private const val EXIF = 0x08

    private fun isMovingWebp(b: ByteArray) =
        b.size > 30 && starts(b, "RIFF") && starts(b, "WEBP", 8) && starts(b, "VP8X", 12) &&
            b[20].toInt() and ANIMATION != 0

    /** Null when it is cut short. */
    private fun webpWithoutNotes(b: ByteArray): ByteArray? {
        val out = ByteArrayOutputStream(b.size)
        out.write(b, 0, 12)
        var at = 12
        while (at + 8 <= b.size) {
            val size = (0..3).sumOf { (b[at + 4 + it].toLong() and 0xFF) shl (8 * it) }
            val end = at + 8 + size
            if (end > b.size) return null
            // Every chunk takes an even number of bytes.
            val next = minOf(end + size % 2, b.size.toLong()).toInt()
            if (!starts(b, "EXIF", at) && !starts(b, "XMP ", at)) out.write(b, at, next - at)
            at = next
        }
        val kept = out.toByteArray()
        kept[20] = (kept[20].toInt() and (XMP or EXIF).inv()).toByte()
        val length = kept.size - 8
        for (i in 0..3) kept[4 + i] = (length shr (8 * i)).toByte()
        return kept
    }

    private fun starts(b: ByteArray, text: String, at: Int = 0) =
        at + text.length <= b.size && text.indices.all { b[at + it] == text[it].code.toByte() }

    private fun indexOf(b: ByteArray, text: String): Int =
        (0..minOf(b.size - text.length, MAX_GIF_HEADER)).firstOrNull { starts(b, text, it) } ?: -1
}
