@file:androidx.annotation.OptIn(androidx.media3.common.util.UnstableApi::class)

package com.abhicreations.procut

import android.content.Context
import android.graphics.Bitmap
import android.media.MediaCodecList
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.util.LruCache
import android.view.Surface
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.ChannelMixingAudioProcessor
import androidx.media3.common.audio.ChannelMixingMatrix
import androidx.media3.common.audio.DefaultGainProvider
import androidx.media3.common.audio.GainProcessor
import androidx.media3.common.audio.SpeedProvider
import androidx.media3.common.util.ExperimentalApi
import androidx.media3.common.util.Size
import androidx.media3.transformer.Composition
import androidx.media3.transformer.CompositionPlayer
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import androidx.media3.transformer.VideoEncoderSettings
import org.json.JSONObject
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min

/** Turns the project JSON into a Media3 composition, for the live preview and for the export. */
@OptIn(ExperimentalApi::class)
class Engine(private val ctx: Context, private val send: (Map<String, Any?>) -> Unit) {
    private val main = Handler(Looper.getMainLooper())
    private val bg = Executors.newSingleThreadExecutor()
    private var player: CompositionPlayer? = null
    private var surface: Surface? = null
    private var surfaceSize = Size(720, 1280)
    private val holders = HashMap<String, Holder>()
    private var transformer: Transformer? = null
    private val tails = object : LruCache<String, List<Bitmap>>(120_000) {
        override fun sizeOf(key: String, value: List<Bitmap>) = max(1, value.sumOf { it.byteCount } / 1024)
    }

    private class ConstSpeed(val v: Float) : SpeedProvider {
        override fun getSpeed(timeUs: Long) = v
        override fun getNextSpeedChangeTimeUs(timeUs: Long) = C.TIME_UNSET
    }

    private fun audioFx(volume: Double, fadeInUs: Long, fadeOutUs: Long, durUs: Long): List<AudioProcessor> {
        val mix = ChannelMixingAudioProcessor()
        for (n in 1..6) mix.putChannelMixingMatrix(ChannelMixingMatrix.createForConstantPower(n, 2))
        val v = volume.toFloat()
        val g = DefaultGainProvider.Builder(v)
        if (fadeInUs > 1000) g.addFadeAt(0, min(fadeInUs, durUs)) { i, d -> v * i / max(1L, d) }
        if (fadeOutUs > 1000) g.addFadeAt(max(0, durUs - fadeOutUs), min(fadeOutUs, durUs)) { i, d -> v * (1f - i.toFloat() / max(1L, d)) }
        return listOf(mix, GainProcessor(g.build()))
    }

    private fun build(p: JSONObject, export: Boolean, fps: Int): Composition {
        val w = p.getInt("w")
        val h = p.getInt("h")
        val clips = p.getJSONArray("clips")
        val seq = EditedMediaItemSequence.Builder(setOf(C.TRACK_TYPE_AUDIO, C.TRACK_TYPE_VIDEO))
        var at = 0L
        var prev: JSONObject? = null
        var prevHolder: Holder? = null
        val mine = if (export) HashMap() else holders
        mine.clear()
        for (i in 0 until clips.length()) {
            val c = clips.getJSONObject(i)
            val speed = c.optDouble("speed", 1.0)
            val image = c.getString("type") == "image"
            val inMs = c.getLong("inMs")
            val outMs = c.getLong("outMs")
            val durUs = if (image) (outMs - inMs) * 1000 else ((outMs - inMs) * 1000 / speed).toLong()
            val holder = Holder(Look(c, at, durUs))
            mine[c.getString("id")] = holder
            var tail: Tail? = null
            val pr = prev
            val ph = prevHolder
            if (pr != null && ph != null) {
                val trMs = if (c.optString("tr").isEmpty()) 0L else c.optLong("trMs")
                if (trMs > 0) {
                    val big = if (export) 1920 else 960
                    val key = "${pr.getString("uri")}|${pr.getLong("outMs")}|${pr.optDouble("speed", 1.0)}|$trMs|$big"
                    val make = { synchronized(tails) { tails.get(key) } ?: tailFrames(pr, trMs, big).also { synchronized(tails) { tails.put(key, it) } } }
                    if (!export) bg.execute { runCatching { make() } }
                    tail = Tail(make, { ph.look }, ph.look.durUs / 1e6f)
                }
            }
            val uri = Uri.parse(c.getString("uri"))
            val mi = MediaItem.Builder().setUri(uri)
            if (image) {
                mi.setImageDurationMs(outMs - inMs)
                c.optString("mime").ifEmpty { null }?.let { mi.setMimeType(it) }
            } else mi.setClippingConfiguration(MediaItem.ClippingConfiguration.Builder().setStartPositionMs(inMs).setEndPositionMs(outMs).build())
            val e = EditedMediaItem.Builder(mi.build())
            e.setDurationUs(if (image) durUs else max(outMs, c.getLong("srcMs")) * 1000)
            if (image || export) e.setFrameRate(fps)
            if (!image && (c.optBoolean("mute") || !c.optBoolean("hasAudio", true))) e.setRemoveAudio(true)
            if (!image && speed != 1.0) e.setSpeed(ConstSpeed(speed.toFloat()))
            val au = if (image) emptyList() else audioFx(c.optDouble("volume", 1.0), c.optLong("fadeInMs") * 1000, c.optLong("fadeOutMs") * 1000, durUs)
            e.setEffects(Effects(au, listOf<Effect>(ClipFx(holder, w, h, tail))))
            seq.addItem(e.build())
            at += durUs
            prev = c
            prevHolder = holder
        }
        val total = at
        // Songs and voices: put the ones that do not overlap on the same track.
        class Track(val b: EditedMediaItemSequence.Builder, var end: Long)
        val tracks = ArrayList<Track>()
        val songs = p.optJSONArray("audio")
        val list = (0 until (songs?.length() ?: 0)).map { songs!!.getJSONObject(it) }.sortedBy { it.getLong("startMs") }
        for (a in list) {
            val start = a.getLong("startMs") * 1000
            val speed = a.optDouble("speed", 1.0)
            var outMs = a.getLong("outMs")
            val inMs = a.getLong("inMs")
            var dur = ((outMs - inMs) * 1000 / speed).toLong()
            if (start >= total - 50_000) continue
            if (start + dur > total) { dur = total - start; outMs = inMs + (dur * speed / 1000).toLong() }
            if (outMs - inMs < 40) continue
            val t = tracks.firstOrNull { it.end <= start } ?: Track(EditedMediaItemSequence.Builder(setOf(C.TRACK_TYPE_AUDIO)), 0L).also { tracks.add(it) }
            if (start - t.end > 1000) t.b.addGap(start - t.end)
            val mi = MediaItem.Builder().setUri(a.getString("uri"))
                .setClippingConfiguration(MediaItem.ClippingConfiguration.Builder().setStartPositionMs(inMs).setEndPositionMs(outMs).build()).build()
            val e = EditedMediaItem.Builder(mi).setRemoveVideo(true).setDurationUs(max(outMs, a.getLong("srcMs")) * 1000)
            if (speed != 1.0) e.setSpeed(ConstSpeed(speed.toFloat()))
            e.setEffects(Effects(audioFx(a.optDouble("volume", 1.0), a.optLong("fadeInMs") * 1000, a.optLong("fadeOutMs") * 1000, dur), emptyList()))
            t.b.addItem(e.build())
            t.end = start + dur
        }
        val over = p.optJSONArray("overlays")
        val fx = if (over != null && over.length() > 0) listOf<Effect>(OverFx((0 until over.length()).map { Over(over.getJSONObject(it)) })) else emptyList()
        return Composition.Builder(listOf(seq.build()) + tracks.map { it.b.build() })
            .setEffects(Effects(emptyList(), fx))
            .setHdrMode(Composition.HDR_MODE_TONE_MAP_HDR_TO_SDR_USING_OPEN_GL)
            .build()
    }

    /** What the previous clip shows while the transition runs: it keeps moving if there is video left after the cut. */
    private fun tailFrames(c: JSONObject, trMs: Long, big: Int): List<Bitmap> {
        val uri = Uri.parse(c.getString("uri"))
        if (c.getString("type") == "image") return listOfNotNull(Media.bitmap(ctx, uri, big))
        val out = c.getLong("outMs")
        val src = c.getLong("srcMs")
        val speed = c.optDouble("speed", 1.0)
        val left = min((trMs * speed).toLong(), src - out - 80)
        val n = if (left < 120) 1 else min(10, max(2, ceil(trMs * 14 / 1000.0).toInt()))
        val list = ArrayList<Bitmap>()
        for (i in 0 until n) {
            val at = if (n == 1) max(0, out - 45) else out + (left * i / n)
            Media.frame(ctx, uri, at, big, true)?.let { list.add(it) }
        }
        if (list.isEmpty()) Media.frame(ctx, uri, max(0, out - 300), big, false)?.let { list.add(it) }
        return list
    }

    // ---- preview ----
    fun setSurface(s: Surface?, w: Int, h: Int) {
        surface = s
        surfaceSize = Size(w, h)
        val p = player ?: return
        if (s == null) p.clearVideoSurface() else p.setVideoSurface(s, surfaceSize)
    }

    private var retries = 0
    private var lastJson: String? = null
    private var lastAt = 0L

    fun load(json: String, atMs: Long) {
        lastJson = json; lastAt = atMs
        val p = JSONObject(json)
        if (p.getJSONArray("clips").length() == 0) { release(); return }
        val old = player
        val wasPlaying = old?.playWhenReady == true
        val pl = old ?: CompositionPlayer.Builder(ctx).experimentalSetEnableReplayableCache(true).build().also { n ->
            player = n
            n.addListener(object : Player.Listener {
                override fun onPlaybackStateChanged(s: Int) { send(mapOf("ev" to "state", "s" to s)); if (s == Player.STATE_ENDED) n.pause() }
                override fun onIsPlayingChanged(b: Boolean) { send(mapOf("ev" to "playing", "on" to b, "ms" to n.currentPosition)); if (b) main.post(tick) }
                override fun onRenderedFirstFrame() { retries = 0; send(mapOf("ev" to "frame")) }
                override fun onPlayerError(e: PlaybackException) {
                    Log.e(TAG, "player", e)
                    // A busy phone can miss a deadline while the preview is rebuilt: start again quietly.
                    val j = lastJson
                    if (j != null && retries < 3 && e.errorCode == PlaybackException.ERROR_CODE_TIMEOUT) {
                        retries++
                        val at = lastAt
                        drop()
                        main.postDelayed({ if (player == null && lastJson === j) load(j, at) }, 350L * retries)
                        return
                    }
                    send(mapOf("ev" to "error", "msg" to (e.cause?.message ?: e.message)))
                    drop()
                }
            })
            surface?.let { n.setVideoSurface(it, surfaceSize) }
        }
        pl.setComposition(build(p, false, 30), max(0, atMs))
        pl.prepare()
        pl.playWhenReady = wasPlaying
    }

    private fun drop() { player?.release(); player = null }

    /** Only looks changed (filter, colour, position...): no reload. */
    fun looks(json: String) {
        val clips = JSONObject(json).getJSONArray("clips")
        for (i in 0 until clips.length()) {
            val c = clips.getJSONObject(i)
            val h = holders[c.getString("id")] ?: continue
            h.look = Look(c, h.look.startUs, h.look.durUs)
        }
        val p = player ?: return
        if (!p.isPlaying) runCatching { p.experimentalRedrawLastFrame() }.onFailure { p.seekTo(p.currentPosition) }
    }

    private val tick = object : Runnable {
        override fun run() {
            val p = player ?: return
            if (!p.isPlaying) return
            send(mapOf("ev" to "pos", "ms" to p.currentPosition))
            main.postDelayed(this, 16)
        }
    }

    fun play() { player?.let { if (it.playbackState == Player.STATE_ENDED) it.seekTo(0); it.play() } }
    fun pause() { player?.pause() }
    fun seek(ms: Long) { lastAt = ms; player?.seekTo(max(0, ms)) }
    fun scrub(on: Boolean) { runCatching { player?.setScrubbingModeEnabled(on) } }
    fun release() { lastJson = null; drop() }

    // ---- export ----
    fun caps(): Map<String, Any> {
        fun best(mime: String): Int {
            var b = 0
            for (c in MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos) {
                if (!c.isEncoder || c.supportedTypes.none { it.equals(mime, true) }) continue
                val v = c.getCapabilitiesForType(mime).videoCapabilities ?: continue
                for ((s, l) in listOf(720 to 1280, 1080 to 1920, 1440 to 2560, 2160 to 3840))
                    if (v.isSizeSupported(l, s) || v.isSizeSupported(s, l)) b = max(b, s)
            }
            return b
        }
        return mapOf("h264" to best(MimeTypes.VIDEO_H264), "h265" to best(MimeTypes.VIDEO_H265), "free" to ctx.cacheDir.usableSpace)
    }

    fun export(json: String, fps: Int, bitrate: Int, hevc: Boolean, name: String) {
        cancelExport()
        release()
        synchronized(tails) { tails.evictAll() }
        val out = File(ctx.cacheDir, "export.mp4").apply { delete() }
        val p = JSONObject(json)
        val t = Transformer.Builder(ctx)
            .setVideoMimeType(if (hevc) MimeTypes.VIDEO_H265 else MimeTypes.VIDEO_H264)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
            .setEncoderFactory(
                DefaultEncoderFactory.Builder(ctx)
                    .setRequestedVideoEncoderSettings(VideoEncoderSettings.Builder().setBitrate(bitrate).build())
                    .setEnableFallback(true).build()
            )
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, r: ExportResult) {
                    transformer = null
                    bg.execute {
                        val res = runCatching { Media.saveVideo(ctx, out, name) }
                        main.post {
                            res.onSuccess {
                                send(mapOf("ev" to "exported", "uri" to it.toString(), "w" to r.width, "h" to r.height, "bytes" to out.length(), "ms" to r.approximateDurationMs, "frames" to r.videoFrameCount, "path" to out.path))
                            }.onFailure { send(mapOf("ev" to "exportError", "msg" to it.message)) }
                        }
                    }
                }

                override fun onError(composition: Composition, r: ExportResult, e: ExportException) {
                    Log.e(TAG, "export", e)
                    transformer = null
                    send(mapOf("ev" to "exportError", "msg" to "${e.errorCodeName}: ${e.cause?.message ?: ""}"))
                }
            }).build()
        transformer = t
        t.start(build(p, true, fps), out.path)
        main.post(object : Runnable {
            val h = ProgressHolder()
            override fun run() {
                val x = transformer ?: return
                if (x !== t) return
                if (x.getProgress(h) == Transformer.PROGRESS_STATE_AVAILABLE) send(mapOf("ev" to "progress", "p" to h.progress))
                main.postDelayed(this, 250)
            }
        })
    }

    fun cancelExport() { transformer?.cancel(); transformer = null }

    companion object { const val TAG = "ProCut" }
}
