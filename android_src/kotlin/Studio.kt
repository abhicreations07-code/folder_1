package com.abhicreations.procut

import android.annotation.SuppressLint
import android.content.ContentValues
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.AudioTrack
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaRecorder
import android.media.RingtoneManager
import android.net.Uri
import android.os.Environment
import android.provider.MediaStore
import org.json.JSONObject
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileOutputStream
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.Executors
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

/** The audio studio, the ringtone maker, the recorder and the lip sync. */
class Studio(private val ctx: Context, private val send: (Map<String, Any?>) -> Unit) {
    private val dir = File(ctx.cacheDir, "studio").apply { mkdirs() }
    private val raws = LinkedHashMap<String, Raw>()

    // ---- opening ----

    /** Reads any sound (or the sound of a video) once; the studio then works on that copy. */
    @Synchronized
    fun raw(uri: String): Raw {
        raws[uri]?.let { if (it.file.exists()) return it }
        while (raws.size >= 4) { val k = raws.keys.first(); raws.remove(k)?.file?.delete() }
        val f = File(dir, "r${System.nanoTime()}.pcm")
        val rate = decode(uri, f)
        if (f.length() < 4000) { f.delete(); throw IllegalStateException("No sound in this file") }
        return Raw(f, rate).also { raws[uri] = it }
    }

    private fun decode(uri: String, to: File): Int {
        val ex = MediaExtractor()
        val u = Uri.parse(uri)
        if (u.scheme == "file") ex.setDataSource(u.path!!) else ex.setDataSource(ctx, u, null)
        val t = (0 until ex.trackCount).firstOrNull { ex.getTrackFormat(it).getString(MediaFormat.KEY_MIME)!!.startsWith("audio/") } ?: throw IllegalStateException("No sound in this file")
        val f = ex.getTrackFormat(t)
        ex.selectTrack(t)
        val c = MediaCodec.createDecoderByType(f.getString(MediaFormat.KEY_MIME)!!)
        var out = 44100
        try {
            c.configure(f, null, null, 0)
            c.start()
            var rate = f.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            var ch = f.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            var float = false
            var re: Resample? = null
            out = if (rate == 48000 || rate == 96000 || rate == 192000 || rate < 44100) 48000 else 44100
            val info = MediaCodec.BufferInfo()
            var eos = false
            var idle = 0
            BufferedOutputStream(FileOutputStream(to), 1 shl 18).use { o ->
                var buf = ByteArray(0)
                fun put(x: FloatArray, n: Int) {
                    if (buf.size < n * 4) buf = ByteArray(n * 4)
                    for (i in 0 until 2 * n) { val s = (x[i] * 32767f).coerceIn(-32768f, 32767f).toInt(); buf[2 * i] = s.toByte(); buf[2 * i + 1] = (s shr 8).toByte() }
                    o.write(buf, 0, n * 4)
                }
                while (idle < 1000) {
                    if (!eos) {
                        val b = c.dequeueInputBuffer(2000)
                        if (b >= 0) {
                            val n = ex.readSampleData(c.getInputBuffer(b)!!, 0)
                            if (n < 0) { c.queueInputBuffer(b, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM); eos = true }
                            else { c.queueInputBuffer(b, 0, n, ex.sampleTime, 0); ex.advance() }
                        }
                    }
                    val b = c.dequeueOutputBuffer(info, 2000)
                    if (b == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                        val g = c.outputFormat
                        rate = g.getInteger(MediaFormat.KEY_SAMPLE_RATE); ch = g.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                        float = g.containsKey(MediaFormat.KEY_PCM_ENCODING) && g.getInteger(MediaFormat.KEY_PCM_ENCODING) == AudioFormat.ENCODING_PCM_FLOAT
                    } else if (b >= 0) {
                        idle = 0
                        val d = c.getOutputBuffer(b)!!
                        d.position(info.offset); d.limit(info.offset + info.size)
                        val p = d.slice().order(ByteOrder.nativeOrder())
                        val n = info.size / (ch * if (float) 4 else 2)
                        val x = FloatArray(n * 2)
                        for (i in 0 until n) {
                            fun v(k: Int) = if (float) p.getFloat((i * ch + k) * 4) else p.getShort((i * ch + k) * 2) / 32768f
                            x[2 * i] = v(0); x[2 * i + 1] = if (ch > 1) v(1) else x[2 * i]
                            if (ch >= 6) { val m = (v(2)) * 0.7f; x[2 * i] = (x[2 * i] + m + v(4) * 0.5f) * 0.6f; x[2 * i + 1] = (x[2 * i + 1] + m + v(5) * 0.5f) * 0.6f }
                        }
                        if (n > 0) {
                            if (rate == out) put(x, n)
                            else { val r = re ?: Resample(rate, out).also { re = it }; val y = r.run(x, n); put(y, y.size / 2) }
                        }
                        c.releaseOutputBuffer(b, false)
                        if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) break
                    } else idle++
                }
            }
        } finally { runCatching { c.stop() }; c.release(); ex.release() }
        return out
    }

    /** Changes the sample rate with a windowed sinc filter. */
    private class Resample(from: Int, to: Int) {
        private val step = from.toDouble() / to
        private val cut = min(1.0, to.toDouble() / from) * 0.94
        private val half = 16
        private var hist = FloatArray(half * 4)
        private var at = half.toDouble()
        private val table = Array(256) { k -> FloatArray(half * 2) { i ->
            val x = i - half + 1 - k / 256.0
            val s = if (abs(x) < 1e-9) cut else sin(PI * x * cut) / (PI * x)
            (s * (0.5 + 0.5 * cos(PI * x / half).coerceIn(-1.0, 1.0)) * if (abs(x) >= half) 0.0 else 1.0).toFloat()
        } }
        fun run(x: FloatArray, n: Int): FloatArray {
            val b = FloatArray(hist.size + n * 2)
            hist.copyInto(b); x.copyInto(b, hist.size, 0, n * 2)
            val m = b.size / 2
            var res = FloatArray((n / step).toInt() * 2 + 64)
            var c = 0
            while (at + half < m) {
                val q = at.toInt(); val t = table[((at - q) * 256).toInt()]
                var l = 0f; var r = 0f
                for (i in 0 until half * 2) { val p = (q - half + 1 + i) * 2; l += b[p] * t[i]; r += b[p + 1] * t[i] }
                if (c + 2 > res.size) res = res.copyOf(res.size * 2)
                res[c++] = l; res[c++] = r
                at += step
            }
            val keep = max(0, at.toInt() - half)
            hist = b.copyOfRange(keep * 2, b.size); at -= keep
            return res.copyOf(c)
        }
    }

    fun open(uri: String): Map<String, Any?> {
        val r = raw(uri)
        return mapOf("ms" to r.ms, "rate" to r.rate, "wave" to wave(r))
    }

    /** The loudest point of every 10 ms. */
    private fun wave(r: Raw): ByteArray {
        val hop = r.rate / 100
        val out = ByteArray((r.frames / hop).toInt() + 1)
        val b = ByteArray(hop * 4)
        r.file.inputStream().buffered(1 shl 18).use { f ->
            for (k in out.indices) {
                val n = f.readNBytes2(b)
                var m = 0
                var i = 0
                while (i + 1 < n) { m = max(m, abs((b[i].toInt() and 255) or (b[i + 1].toInt() shl 8))); i += 8 }
                out[k] = (m shr 7).coerceAtMost(255).toByte()
            }
        }
        return out
    }

    private fun java.io.InputStream.readNBytes2(b: ByteArray): Int { var n = 0; while (n < b.size) { val k = read(b, n, b.size - n); if (k < 0) break; n += k }; return n }

    /** One side at about 11 kHz, for finding things. */
    private fun small(r: Raw, fromMs: Long = 0, toMs: Long = Long.MAX_VALUE): Pair<FloatArray, Int> {
        val re = Resample(r.rate, 11025)
        val a = min(r.frames, fromMs * r.rate / 1000); val z = if (toMs == Long.MAX_VALUE) r.frames else min(r.frames, toMs * r.rate / 1000)
        val mono = FloatArray(((z - a) * 11025 / r.rate).toInt() + 64)
        var n = 0
        val b = ByteBuffer.allocate(4096 * 4).order(ByteOrder.LITTLE_ENDIAN)
        RandomAccessFile(r.file, "r").use { f ->
            f.seek(a * 4)
            var left = z - a
            while (left > 0) {
                val m = min(4096L, left).toInt()
                f.readFully(b.array(), 0, m * 4)
                val y = re.run(FloatArray(m * 2) { b.getShort(it * 2) / 32768f }, m)
                for (i in 0 until y.size / 2) if (n < mono.size) mono[n++] = (y[2 * i] + y[2 * i + 1]) / 2
                left -= m
            }
        }
        return mono.copyOf(n) to 11025
    }

    fun parts(uri: String, lenMs: Int, most: Int): List<Map<String, Any>> {
        val (x, rate) = small(raw(uri))
        return Parts.find(x, rate, lenMs, most).map { mapOf("from" to it.from, "to" to it.to, "score" to it.score.toDouble()) }
    }

    /** Where the song plays in this piece of video. */
    fun sync(video: String, from: Long, to: Long, song: String): Map<String, Any>? {
        val (v, rate) = small(raw(video), from, to)
        val (s, _) = small(raw(song))
        val h = Sync.find(v, s, rate) ?: return null
        return mapOf("songMs" to h.songMs, "sure" to h.sure)
    }

    // ---- listening ----
    private var chain: Chain? = null
    @Volatile private var playing = 0
    @Volatile private var fresh: JSONObject? = null

    private fun chain(j: JSONObject): Chain {
        val bed = j.optString("bed").takeIf { it.isNotEmpty() && it != "null" }?.let { raw(it) }
        return Chain(raw(j.getString("uri")), bed, j)
    }

    fun play(j: JSONObject, fromMs: Long) {
        stop()
        val me = ++playing
        fresh = null
        Thread({
            var t: AudioTrack? = null
            try {
                val c = chain(j)
                if (j.optBoolean("even")) c.auto = level(j, true)
                c.seek(fromMs * c.rate / 1000)
                val fmt = AudioFormat.Builder().setSampleRate(c.rate).setChannelMask(AudioFormat.CHANNEL_OUT_STEREO).setEncoding(AudioFormat.ENCODING_PCM_FLOAT).build()
                val size = (max(AudioTrack.getMinBufferSize(c.rate, AudioFormat.CHANNEL_OUT_STEREO, AudioFormat.ENCODING_PCM_FLOAT), c.rate) + 7) / 8 * 8   // whole frames only
                t = AudioTrack.Builder().setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
                    .setAudioFormat(fmt).setBufferSizeInBytes(size).build()
                val b = FloatArray(Chain.BLOCK * 2)
                val zero = c.at
                var wrote = 0L
                t.play()
                var told = 0L
                while (playing == me) {
                    fresh?.let { fresh = null; if (it.optBoolean("even") && !j.optBoolean("even")) c.auto = level(it, true) else if (!it.optBoolean("even")) c.auto = 1f; c.set(it) }
                    val n = c.pull(b, Chain.BLOCK)
                    if (n <= 0) break
                    t.write(b, 0, n * 2, AudioTrack.WRITE_BLOCKING)
                    wrote += n
                    val now = System.currentTimeMillis()
                    if (now - told > 45) { told = now; send(mapOf("ev" to "studioPos", "ms" to ((zero + (t.playbackHeadPosition.toLong() and 0xffffffffL)) * 1000 / c.rate))) }
                }
                if (playing == me) {
                    // a short sound may be smaller than the buffer: silence pushes it out
                    val z = FloatArray(Chain.BLOCK * 2)
                    var k = 0
                    while (playing == me && (t.playbackHeadPosition.toLong() and 0xffffffffL) < wrote && k++ < 400) {
                        t.write(z, 0, z.size, AudioTrack.WRITE_NON_BLOCKING)
                        send(mapOf("ev" to "studioPos", "ms" to min(c.total, zero + (t.playbackHeadPosition.toLong() and 0xffffffffL)) * 1000 / c.rate))
                        Thread.sleep(20)
                    }
                }
                c.close()
            } catch (e: Exception) {
                android.util.Log.e("ProCut", "studio play", e)
                send(mapOf("ev" to "studioError", "msg" to e.message))
            } finally {
                t?.release()
                if (playing == me) send(mapOf("ev" to "studioEnd"))
            }
        }, "studio-play").start()
    }

    private var levelKey = ""
    private var levelIs = 1f
    @Synchronized
    private fun level(j: JSONObject, quick: Boolean = false): Float {
        val k = j.toString() + quick
        if (k != levelKey) { val c = chain(j); levelIs = Chain.even(c, quick); c.close(); levelKey = k }
        return levelIs
    }

    fun set(j: JSONObject) { fresh = j }
    fun stop() { playing++ }

    // ---- saving ----

    /** Writes the finished sound. kind: mp3, m4a or wav. */
    fun save(j: JSONObject, kind: String, kbps: Int, to: File) {
        val gain = if (j.optBoolean("even")) level(j) else 1f
        val c = chain(j)
        c.auto = gain
        c.seek(0)
        to.parentFile?.mkdirs()
        try {
            var last = -1
            fun next(b: FloatArray, s: ShortArray): Int {
                val n = c.pull(b, Chain.BLOCK)
                for (i in 0 until 2 * n) s[i] = (b[i] * 32767f).roundToInt().coerceIn(-32768, 32767).toShort()
                val p = (c.at * 100 / max(1, c.total)).toInt()
                if (p != last) { last = p; send(mapOf("ev" to "studioSave", "p" to p)) }
                return n
            }
            val b = FloatArray(Chain.BLOCK * 2); val s = ShortArray(Chain.BLOCK * 2)
            when (kind) {
                "wav" -> RandomAccessFile(to, "rw").use { f ->
                    f.setLength(0); f.write(ByteArray(44))
                    val o = ByteBuffer.allocate(Chain.BLOCK * 4).order(ByteOrder.LITTLE_ENDIAN)
                    while (true) { val n = next(b, s); if (n <= 0) break; o.clear(); for (i in 0 until 2 * n) o.putShort(s[i]); f.write(o.array(), 0, n * 4) }
                    val size = (f.length() - 44).toInt()
                    val h = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
                    h.put("RIFF".toByteArray()).putInt(36 + size).put("WAVEfmt ".toByteArray()).putInt(16).putShort(1).putShort(2).putInt(c.rate).putInt(c.rate * 4).putShort(4).putShort(16).put("data".toByteArray()).putInt(size)
                    f.seek(0); f.write(h.array())
                }
                "mp3" -> BufferedOutputStream(FileOutputStream(to)).use { o ->
                    val h = Mp3.open(c.rate, kbps)
                    if (h == 0L) throw IllegalStateException("MP3 could not start")
                    val x = ByteArray(20000)
                    while (true) { val n = next(b, s); if (n <= 0) break; val k = Mp3.put(h, s, n, x); if (k > 0) o.write(x, 0, k) }
                    val k = Mp3.end(h, x); if (k > 0) o.write(x, 0, k)
                }
                else -> aac(c.rate, kbps, to, b, s, ::next)
            }
        } finally { c.close() }
    }

    private fun aac(rate: Int, kbps: Int, to: File, b: FloatArray, s: ShortArray, next: (FloatArray, ShortArray) -> Int) {
        val f = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, rate, 2)
        f.setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
        f.setInteger(MediaFormat.KEY_BIT_RATE, kbps * 1000)
        f.setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, Chain.BLOCK * 4)
        val c = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
        to.delete()
        val m = MediaMuxer(to.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        try {
            c.configure(f, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            c.start()
            val info = MediaCodec.BufferInfo()
            var track = -1; var frames = 0L; var eos = false
            while (true) {
                if (!eos) {
                    val i = c.dequeueInputBuffer(5000)
                    if (i >= 0) {
                        val n = next(b, s)
                        val us = frames * 1_000_000 / rate
                        if (n <= 0) { c.queueInputBuffer(i, 0, 0, us, MediaCodec.BUFFER_FLAG_END_OF_STREAM); eos = true }
                        else { c.getInputBuffer(i)!!.order(ByteOrder.nativeOrder()).asShortBuffer().put(s, 0, 2 * n); c.queueInputBuffer(i, 0, n * 4, us, 0); frames += n }
                    }
                }
                val o = c.dequeueOutputBuffer(info, 5000)
                if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) { track = m.addTrack(c.outputFormat); m.start() }
                else if (o >= 0) {
                    if (info.size > 0 && info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0) m.writeSampleData(track, c.getOutputBuffer(o)!!, info)
                    c.releaseOutputBuffer(o, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) break
                }
            }
        } finally { runCatching { c.stop() }; c.release(); runCatching { m.stop() }; m.release() }
    }

    /** Copies a finished sound to where the phone's own apps find it. place: ring, note, alarm or music. */
    fun toPhone(f: File, name: String, place: String): Uri {
        val ext = f.extension
        val v = ContentValues().apply {
            put(MediaStore.Audio.Media.DISPLAY_NAME, "$name.$ext")
            put(MediaStore.Audio.Media.TITLE, name)
            put(MediaStore.Audio.Media.MIME_TYPE, when (ext) { "mp3" -> "audio/mpeg"; "wav" -> "audio/x-wav"; else -> "audio/mp4" })
            put(MediaStore.Audio.Media.RELATIVE_PATH, when (place) { "ring" -> Environment.DIRECTORY_RINGTONES; "note" -> Environment.DIRECTORY_NOTIFICATIONS; "alarm" -> Environment.DIRECTORY_ALARMS; else -> Environment.DIRECTORY_MUSIC + "/ProCut" })
            put(MediaStore.Audio.Media.IS_RINGTONE, place == "ring")
            put(MediaStore.Audio.Media.IS_NOTIFICATION, place == "note")
            put(MediaStore.Audio.Media.IS_ALARM, place == "alarm")
            put(MediaStore.Audio.Media.IS_MUSIC, place == "music")
            put(MediaStore.Audio.Media.IS_PENDING, 1)
        }
        val r = ctx.contentResolver
        val u = r.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, v) ?: throw IllegalStateException("The phone did not accept the file")
        r.openOutputStream(u)!!.use { o -> f.inputStream().use { it.copyTo(o, 1 shl 18) } }
        r.update(u, ContentValues().apply { put(MediaStore.Audio.Media.IS_PENDING, 0) }, null, null)
        return u
    }

    fun makeRing(u: Uri, place: String) = RingtoneManager.setActualDefaultRingtoneUri(
        ctx, when (place) { "note" -> RingtoneManager.TYPE_NOTIFICATION; "alarm" -> RingtoneManager.TYPE_ALARM; else -> RingtoneManager.TYPE_RINGTONE }, u)

    // ---- recording ----
    @Volatile private var recOn = false
    @Volatile private var recPause = false
    private var recThread: Thread? = null
    private var recFile: File? = null
    @Volatile private var recBad: String? = null

    /** Which microphone will be used: a sound card or USB microphone when one is connected. */
    private fun mic(): AudioDeviceInfo? {
        val l = (ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager).getDevices(AudioManager.GET_DEVICES_INPUTS)
        return l.firstOrNull { it.type == AudioDeviceInfo.TYPE_USB_DEVICE || it.type == AudioDeviceInfo.TYPE_USB_HEADSET || it.type == AudioDeviceInfo.TYPE_USB_ACCESSORY }
            ?: l.firstOrNull { it.type == AudioDeviceInfo.TYPE_WIRED_HEADSET }
    }

    fun micName(): String = mic().let { if (it == null) "Phone mic" else if (it.type == AudioDeviceInfo.TYPE_WIRED_HEADSET) "Wired mic" else "${it.productName}" }

    /** 48 kHz, unchanged by the phone's call processing where the phone allows it. */
    @SuppressLint("MissingPermission")
    fun recStart() {
        val f = File(File(ctx.filesDir, "media").apply { mkdirs() }, "rec_${System.currentTimeMillis()}.wav")
        val am = ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val pure = am.getProperty(AudioManager.PROPERTY_SUPPORT_AUDIO_SOURCE_UNPROCESSED) == "true"
        val dev = mic()
        var r: AudioRecord? = null
        for (src in listOf(if (pure && dev != null) MediaRecorder.AudioSource.UNPROCESSED else MediaRecorder.AudioSource.VOICE_RECOGNITION, MediaRecorder.AudioSource.MIC)) {
            for (ch in listOf(AudioFormat.CHANNEL_IN_STEREO, AudioFormat.CHANNEL_IN_MONO)) {
                val x = runCatching {
                    AudioRecord.Builder().setAudioSource(src).setAudioFormat(AudioFormat.Builder().setSampleRate(48000).setChannelMask(ch).setEncoding(AudioFormat.ENCODING_PCM_16BIT).build())
                        .setBufferSizeInBytes(max(48000 * 2, AudioRecord.getMinBufferSize(48000, ch, AudioFormat.ENCODING_PCM_16BIT) * 2)).build()
                }.getOrNull() ?: continue
                if (x.state != AudioRecord.STATE_INITIALIZED) { x.release(); continue }
                if (dev != null) x.preferredDevice = dev
                x.startRecording()
                if (x.recordingState == AudioRecord.RECORDSTATE_RECORDING) { r = x; break }
                x.release()
            }
            if (r != null) break
        }
        val rec = r ?: throw IllegalStateException("The microphone is busy")
        recOn = true; recPause = false; recFile = f; recBad = null
        recThread = Thread({
            val n = rec.channelCount
            val s = ShortArray(960 * n)
            var frames = 0L
            try {
                RandomAccessFile(f, "rw").use { o ->
                    o.setLength(0); o.write(ByteArray(44))
                    val b = ByteBuffer.allocate(s.size * 2).order(ByteOrder.LITTLE_ENDIAN)
                    var told = 0
                    var top = 0
                    while (recOn) {
                        val k = rec.read(s, 0, s.size)
                        if (k < 0) { recBad = "The microphone stopped"; break }
                        for (i in 0 until k) top = max(top, abs(s[i].toInt()))
                        if (!recPause && k > 0) { b.clear(); for (i in 0 until k) b.putShort(s[i]); o.write(b.array(), 0, k * 2); frames += k / n }
                        if (++told % 2 == 0) { send(mapOf("ev" to "recLevel", "v" to top / 32768.0, "ms" to frames * 1000 / 48000)); top = 0 }
                    }
                    val size = (o.length() - 44).toInt()
                    val h = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
                    h.put("RIFF".toByteArray()).putInt(36 + size).put("WAVEfmt ".toByteArray()).putInt(16).putShort(1).putShort(n.toShort()).putInt(48000).putInt(48000 * 2 * n).putShort((2 * n).toShort()).putShort(16).put("data".toByteArray()).putInt(size)
                    o.seek(0); o.write(h.array())
                }
            } catch (e: Exception) { recBad = e.message } finally { runCatching { rec.stop() }; rec.release() }
        }, "studio-rec").apply { priority = Thread.MAX_PRIORITY; start() }
    }

    fun recPause(on: Boolean) { recPause = on }
    val recording get() = recOn

    fun recStop(): String? {
        if (!recOn) return null
        recOn = false
        recThread?.join(3000)
        val f = recFile ?: return null
        return if (f.length() > 10_000) Uri.fromFile(f).toString() else null
    }

    companion object {
        fun tidy(ctx: Context) { File(ctx.cacheDir, "studio").listFiles()?.forEach { it.delete() } }
    }
}
