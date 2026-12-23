package com.asanali.shuffle_alarm

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaDataSource
import android.media.MediaMetadataRetriever
import android.media.MediaPlayer
import android.util.Log
import java.io.File
import kotlin.math.PI
import kotlin.math.min
import kotlin.math.sin

/** The user's own sounds: a copy of each, in the app's private storage. */
class OwnSounds(private val context: Context) {
    // Not in device-protected storage: it stays locked until the first unlock after a restart.
    private val folder get() = File(context.filesDir, "own_sounds")

    fun file(path: String) = File(folder, path.removePrefix("user:").replace(Regex("[^A-Za-z0-9_-]"), "_"))

    /** Keeps [bytes] as the sound at [path], and returns its length, or null if it cannot be read. */
    fun add(path: String, bytes: ByteArray): Long? {
        val file = file(path)
        folder.mkdirs()
        // Under another name first, so that a ring never reads half a file.
        val part = File(folder, "${file.name}.part")
        part.writeBytes(bytes)
        val length = lengthOf(part)
        if (length == null) part.delete() else part.renameTo(file)
        return length
    }

    /** Deletes the copies of all sounds but [paths]. */
    fun keepOnly(paths: Set<String>) {
        val files = paths.map { file(it).name }.toSet()
        folder.listFiles()?.filter { it.name !in files }?.forEach { it.delete() }
    }

    private fun lengthOf(file: File): Long? {
        val reader = MediaMetadataRetriever()
        return try {
            reader.setDataSource(file.path)
            val audio = reader.extractMetadata(MediaMetadataRetriever.METADATA_KEY_HAS_AUDIO) != null
            reader.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull()
                ?.takeIf { audio && it > 0 }
        } catch (e: RuntimeException) {
            Log.w(AlarmStore.TAG, "Could not read a sound: ${e.message}")
            null
        } finally {
            reader.release()
        }
    }
}

/** Makes a player for [Clip]s, on the alarm volume of the phone. */
class ClipPlayer(private val context: Context) {
    /**
     * A player that is ready to start [clip] at [offset] into it. The tone when the clip has no
     * file, or one that cannot be read, such as one of the user's own before the first unlock.
     */
    fun prepare(clip: Clip, offset: Long): MediaPlayer =
        clip.path.takeIf { it.isNotEmpty() }?.let { load(clip, clip.from + offset) { source(it) } }
            ?: load(clip, offset) { setDataSource(Tone) }
            ?: throw IllegalStateException("No sound can play")

    /** Whether the file of [path] can be read. */
    fun canRead(path: String) = path.isEmpty() ||
        load(Clip("", path, 0, 0, 0f), 0) { source(path) }?.also { it.release() } != null

    private fun MediaPlayer.source(path: String) {
        if (path.startsWith("user:")) {
            setDataSource(OwnSounds(context).file(path).path)
        } else {
            context.assets.openFd("flutter_assets/$path").use {
                setDataSource(it.fileDescriptor, it.startOffset, it.length)
            }
        }
    }

    private fun load(clip: Clip, from: Long, source: MediaPlayer.() -> Unit): MediaPlayer? {
        val player = MediaPlayer()
        return try {
            player.setAudioAttributes(ATTRIBUTES)
            player.source()
            player.setVolume(clip.volume, clip.volume)
            player.prepare()
            if (from > 0) player.seekTo(from.toInt())
            player
        } catch (e: Exception) {
            Log.w(AlarmStore.TAG, "Could not read ${clip.path.ifEmpty { "the tone" }}: $e")
            player.release()
            null
        }
    }

    companion object {
        /** Android 17 mutes a closed app, except an alarm clock that plays as an alarm. */
        val ATTRIBUTES: AudioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
    }
}

/** A WAV file in memory: two short beeps each second, for [Ring.TONE_LENGTH]. */
private object Tone : MediaDataSource() {
    private const val RATE = 16_000

    private val second = ByteArray(RATE * 2).also { bytes ->
        for (i in 0 until RATE) {
            val ms = i * 1000 / RATE
            val beep = if (ms < 500) ms % 250 else 200
            // Soft edges, so that it does not click.
            val loud = if (beep >= 150) 0.0 else min(1.0, min(beep, 150 - beep) / 10.0)
            val value = (sin(2 * PI * 880 * i / RATE) * loud * 0.8 * Short.MAX_VALUE).toInt()
            bytes[i * 2] = value.toByte()
            bytes[i * 2 + 1] = (value shr 8).toByte()
        }
    }

    private val length = (Ring.TONE_LENGTH / 1000).toInt() * second.size

    private val header = java.nio.ByteBuffer.allocate(44).order(java.nio.ByteOrder.LITTLE_ENDIAN)
        .put("RIFF".toByteArray()).putInt(36 + length).put("WAVEfmt ".toByteArray()).putInt(16)
        .putShort(1).putShort(1).putInt(RATE).putInt(RATE * 2).putShort(2).putShort(16)
        .put("data".toByteArray()).putInt(length).array()

    override fun getSize() = (header.size + length).toLong()

    override fun readAt(position: Long, buffer: ByteArray, offset: Int, size: Int): Int {
        if (position >= getSize()) return -1
        val count = min(size.toLong(), getSize() - position).toInt()
        for (i in 0 until count) {
            val at = (position + i).toInt()
            buffer[offset + i] = if (at < header.size) header[at] else second[(at - header.size) % second.size]
        }
        return count
    }

    override fun close() = Unit
}
