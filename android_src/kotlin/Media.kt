package com.abhicreations.procut

import android.content.ContentValues
import android.content.Context
import android.graphics.Bitmap
import android.graphics.ImageDecoder
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Environment
import android.provider.MediaStore
import android.provider.OpenableColumns
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Reading files on the phone: details, pictures from the video, sound shape, saving. */
object Media {
    private fun reader(ctx: Context, uri: Uri) = MediaMetadataRetriever().apply { if (uri.scheme == "file") setDataSource(uri.path) else setDataSource(ctx, uri) }

    fun probe(ctx: Context, uri: Uri): Map<String, Any?>? {
        val mime = (if (uri.scheme == "file") mimeOf(uri.path ?: "") else ctx.contentResolver.getType(uri)) ?: ""
        var name = uri.lastPathSegment ?: "media"
        if (uri.scheme == "content") runCatching {
            ctx.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { if (it.moveToFirst()) name = it.getString(0) ?: name }
        }
        if (mime.startsWith("image/")) {
            var w = 0; var h = 0
            runCatching {
                ImageDecoder.decodeBitmap(source(ctx, uri)) { d, info, _ -> w = info.size.width; h = info.size.height; d.setTargetSize(8, 8) }
            }.onFailure { return null }
            return mapOf("uri" to uri.toString(), "type" to "image", "mime" to mime, "name" to name, "srcMs" to 4000, "w" to w, "h" to h, "hasAudio" to false)
        }
        return runCatching {
            reader(ctx, uri).use { r ->
                fun s(k: Int) = r.extractMetadata(k)
                val video = s(MediaMetadataRetriever.METADATA_KEY_HAS_VIDEO) != null
                var w = s(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toInt() ?: 0
                var h = s(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toInt() ?: 0
                if ((s(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toInt() ?: 0) % 180 != 0) { val x = w; w = h; h = x }
                val ms = s(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLong() ?: 0
                if (ms <= 0) null
                else mapOf("uri" to uri.toString(), "type" to if (video) "video" else "audio", "mime" to mime, "name" to name, "srcMs" to ms, "w" to w, "h" to h,
                    "hasAudio" to (s(MediaMetadataRetriever.METADATA_KEY_HAS_AUDIO) != null))
            }
        }.getOrNull()
    }

    private fun mimeOf(p: String) = when (p.substringAfterLast('.').lowercase()) {
        "jpg", "jpeg" -> "image/jpeg"; "png" -> "image/png"; "webp" -> "image/webp"; "mp4" -> "video/mp4"; "m4a" -> "audio/mp4"; "mp3" -> "audio/mpeg"; "wav" -> "audio/x-wav"; else -> null
    }

    private fun source(ctx: Context, uri: Uri) = if (uri.scheme == "file") ImageDecoder.createSource(File(uri.path!!)) else ImageDecoder.createSource(ctx.contentResolver, uri)

    fun bitmap(ctx: Context, uri: Uri, big: Int): Bitmap? = runCatching {
        ImageDecoder.decodeBitmap(source(ctx, uri)) { d, info, _ ->
            d.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            val k = min(1f, big.toFloat() / max(info.size.width, info.size.height))
            d.setTargetSize(max(1, (info.size.width * k).roundToInt()), max(1, (info.size.height * k).roundToInt()))
        }
    }.getOrNull()

    private fun grab(r: MediaMetadataRetriever, ms: Long, big: Int, exact: Boolean): Bitmap? {
        val w = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toInt() ?: return null
        val h = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toInt() ?: return null
        val turned = (r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toInt() ?: 0) % 180 != 0
        val dw = if (turned) h else w
        val dh = if (turned) w else h
        val k = min(1f, big.toFloat() / max(dw, dh))
        val o = if (exact) MediaMetadataRetriever.OPTION_CLOSEST else MediaMetadataRetriever.OPTION_CLOSEST_SYNC
        return r.getScaledFrameAtTime(ms * 1000, o, max(2, (dw * k).roundToInt()), max(2, (dh * k).roundToInt()))
    }

    fun frame(ctx: Context, uri: Uri, ms: Long, big: Int, exact: Boolean): Bitmap? = runCatching { reader(ctx, uri).use { grab(it, ms, big, exact) } }.getOrNull()

    private fun jpg(b: Bitmap, q: Int) = ByteArrayOutputStream().also { b.compress(Bitmap.CompressFormat.JPEG, q, it) }.toByteArray()

    private var lastUri: String? = null
    private var last: MediaMetadataRetriever? = null

    /** Small pictures for the timeline. Always called from one background thread. */
    fun thumb(ctx: Context, uri: String, image: Boolean, ms: Long, big: Int): ByteArray? {
        if (image) return bitmap(ctx, Uri.parse(uri), big)?.let { jpg(it, 82) }
        return runCatching {
            if (lastUri != uri) { last?.release(); last = reader(ctx, Uri.parse(uri)); lastUri = uri }
            grab(last!!, ms, big, false)?.let { jpg(it, 78) }
        }.getOrNull()
    }

    fun freeze(ctx: Context, uri: String, ms: Long): String? {
        val b = frame(ctx, Uri.parse(uri), ms, 3840, true) ?: return null
        val f = File(File(ctx.filesDir, "media").apply { mkdirs() }, "freeze_${System.currentTimeMillis()}.jpg")
        f.outputStream().use { b.compress(Bitmap.CompressFormat.JPEG, 95, it) }
        return Uri.fromFile(f).toString()
    }

    /** Loudness, one byte for every 50 ms. */
    fun wave(ctx: Context, uri: String): ByteArray? = runCatching {
        val ex = MediaExtractor()
        val u = Uri.parse(uri)
        if (u.scheme == "file") ex.setDataSource(u.path!!) else ex.setDataSource(ctx, u, null)
        val i = (0 until ex.trackCount).firstOrNull { ex.getTrackFormat(it).getString(MediaFormat.KEY_MIME)!!.startsWith("audio/") } ?: return null
        val f = ex.getTrackFormat(i)
        ex.selectTrack(i)
        val c = MediaCodec.createDecoderByType(f.getString(MediaFormat.KEY_MIME)!!)
        c.configure(f, null, null, 0)
        c.start()
        val total = (f.getLong(MediaFormat.KEY_DURATION) / 50_000).toInt() + 2
        val peaks = FloatArray(min(total, 72_000))
        val info = MediaCodec.BufferInfo()
        var eos = false
        var idle = 0
        while (idle < 400) {
            if (!eos) {
                val b = c.dequeueInputBuffer(2000)
                if (b >= 0) {
                    val n = ex.readSampleData(c.getInputBuffer(b)!!, 0)
                    if (n < 0) { c.queueInputBuffer(b, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM); eos = true }
                    else { c.queueInputBuffer(b, 0, n, ex.sampleTime, 0); ex.advance() }
                }
            }
            val o = c.dequeueOutputBuffer(info, 2000)
            if (o >= 0) {
                idle = 0
                val s = c.getOutputBuffer(o)!!.asShortBuffer()
                var m = 0
                var k = 0
                while (k < s.limit()) { m = max(m, abs(s.get(k).toInt())); k += 8 }
                val at = (info.presentationTimeUs / 50_000).toInt()
                if (at in peaks.indices) peaks[at] = max(peaks[at], m / 32768f)
                c.releaseOutputBuffer(o, false)
                if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) break
            } else idle++
        }
        c.stop(); c.release(); ex.release()
        for (k in 1 until peaks.size) if (peaks[k] == 0f) peaks[k] = peaks[k - 1] * 0.8f
        ByteArray(peaks.size) { (peaks[it] * 255).toInt().coerceIn(0, 255).toByte() }
    }.getOrNull()

    fun saveVideo(ctx: Context, f: File, name: String): Uri {
        val v = ContentValues().apply {
            put(MediaStore.Video.Media.DISPLAY_NAME, "$name.mp4")
            put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
            put(MediaStore.Video.Media.RELATIVE_PATH, Environment.DIRECTORY_MOVIES + "/ProCut")
            put(MediaStore.Video.Media.IS_PENDING, 1)
        }
        val r = ctx.contentResolver
        val u = r.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, v) ?: throw IllegalStateException("Gallery did not accept the file")
        r.openOutputStream(u)!!.use { o -> f.inputStream().use { it.copyTo(o, 1 shl 20) } }
        r.update(u, ContentValues().apply { put(MediaStore.Video.Media.IS_PENDING, 0) }, null, null)
        return u
    }
}
