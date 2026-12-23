package com.example.notification_keeper.media

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class MovingPictureTest {
    private fun chunk(name: String, content: ByteArray): ByteArray {
        val size = ByteArray(4) { (content.size shr (8 * it)).toByte() }
        return name.toByteArray() + size + content + ByteArray(content.size % 2)
    }

    private fun webp(flags: Int, vararg chunks: ByteArray): ByteArray {
        val body = "WEBP".toByteArray() + chunk("VP8X", byteArrayOf(flags.toByte()) + ByteArray(9)) +
            chunks.fold(ByteArray(0)) { all, next -> all + next }
        return chunk("RIFF", body)
    }

    private val frames = arrayOf(chunk("ANIM", ByteArray(6)), chunk("ANMF", ByteArray(33) { 7 }), chunk("ANMF", ByteArray(40) { 8 }))

    @Test
    fun `a moving sticker keeps its frames and loses its notes`() {
        val noted = webp(0x10 or 0x02 or 0x08 or 0x04, *frames, chunk("EXIF", ByteArray(21) { 1 }), chunk("XMP ", ByteArray(5)))
        val kept = MovingPicture.of(noted)!!
        assertEquals("webp", kept.extension)
        assertArrayEquals(webp(0x10 or 0x02, *frames), kept.bytes)
    }

    @Test
    fun `one that stands still, or is cut short, is not kept this way`() {
        assertNull(MovingPicture.of(webp(0x10, chunk("VP8 ", ByteArray(40)))))
        assertNull(MovingPicture.of(webp(0x02, *frames).let { it.copyOf(it.size - 12) }))
        assertNull(MovingPicture.of(ByteArray(0)))
        assertNull(MovingPicture.of(ByteArray(100)))
        assertNull(MovingPicture.of("GIF89a".toByteArray() + ByteArray(60)))
    }

    @Test
    fun `a GIF that plays is kept as it is`() {
        val gif = "GIF89a".toByteArray() + ByteArray(20) + "NETSCAPE2.0".toByteArray() + ByteArray(30)
        val kept = MovingPicture.of(gif)!!
        assertEquals("gif", kept.extension)
        assertArrayEquals(gif, kept.bytes)
    }
}
