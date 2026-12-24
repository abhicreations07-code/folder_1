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
import android.util.Pair
import android.view.Surface
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.OverlaySettings
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.VideoCompositorSettings
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.ChannelMixingAudioProcessor
import androidx.media3.common.audio.ChannelMixingMatrix
import androidx.media3.common.audio.SpeedProvider
import androidx.media3.common.util.Clock
import androidx.media3.common.util.ExperimentalApi
import androidx.media3.common.util.Size
import androidx.media3.effect.MultipleInputVideoGraph
import androidx.media3.transformer.Composition
import androidx.media3.transformer.CompositionPlayer
import androidx.media3.exoplayer.mediacodec.MediaCodecSelector
import androidx.media3.transformer.DefaultAssetLoaderFactory
import androidx.media3.transformer.DefaultDecoderFactory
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
import kotlin.math.roundToInt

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

    private fun audioFx(c: JSONObject, durUs: Long): List<AudioProcessor> {
        val mix = ChannelMixingAudioProcessor()
        for (n in 1..6) mix.putChannelMixingMatrix(ChannelMixingMatrix.createForConstantPower(n, 2))
        val fx = c.optInt("snd", 0)
        return listOfNotNull(mix, Sound.pitch(fx), Sound(c.optDouble("volume", 1.0).toFloat(), c.optLong("fadeInMs") * 1000, c.optLong("fadeOutMs") * 1000, durUs, fx, c.optDouble("nr", 0.0).toFloat()))
    }

    /** One video or photo with its cut, speed, sound and look. */
    private fun item(c: JSONObject, holder: Holder, w: Int, h: Int, tail: Tail?, inMs: Long, outMs: Long, durUs: Long, fps: Int, export: Boolean): EditedMediaItem {
        val speed = c.optDouble("speed", 1.0)
        val image = c.getString("type") == "image"
        val mi = MediaItem.Builder().setUri(Uri.parse(c.getString("uri")))
        if (image) {
            mi.setImageDurationMs(outMs - inMs)
            c.optString("mime").ifEmpty { null }?.let { mi.setMimeType(it) }
        } else mi.setClippingConfiguration(MediaItem.ClippingConfiguration.Builder().setStartPositionMs(inMs).setEndPositionMs(outMs).build())
        val e = EditedMediaItem.Builder(mi.build())
        e.setDurationUs(if (image) durUs else max(outMs, c.getLong("srcMs")) * 1000)
        if (image || export) e.setFrameRate(fps)
        if (!image && (c.optBoolean("mute") || !c.optBoolean("hasAudio", true))) e.setRemoveAudio(true)
        if (!image && speed != 1.0) e.setSpeed(ConstSpeed(speed.toFloat()))
        val au = if (image) emptyList() else audioFx(c, durUs)
        e.setEffects(Effects(au, listOf<Effect>(ClipFx(holder, w, h, tail))))
        return e.build()
    }

    /** One row of videos over the main video. */
    private class Row(val b: EditedMediaItemSequence.Builder, val holders: ArrayList<Holder> = ArrayList(), var end: Long = 0)

    private fun rows(p: JSONObject, w: Int, h: Int, total: Long, fps: Int, export: Boolean, mine: HashMap<String, Holder>): List<Row> {
        val arr = p.optJSONArray("layers") ?: return emptyList()
        class L(val c: JSONObject, val start: Long, val dur: Long, val inMs: Long, val outMs: Long, var row: Int = 0)
        val list = ArrayList<L>()
        for (i in 0 until arr.length()) {
            val c = arr.getJSONObject(i)
            val start = c.getLong("startMs") * 1000
            val speed = if (c.getString("type") == "image") 1.0 else c.optDouble("speed", 1.0)
            val inMs = c.getLong("inMs")
            var outMs = c.getLong("outMs")
            var dur = ((outMs - inMs) * 1000 / speed).toLong()
            if (start >= total - 100_000) continue
            if (start + dur > total) { dur = total - start; outMs = inMs + (dur * speed / 1000).toLong() }
            if (outMs - inMs < 60) continue
            // It goes one row above everything earlier that it overlaps, so "later is on top" always holds.
            val l = L(c, start, dur, inMs, outMs)
            l.row = (list.filter { it.start < start + dur && start < it.start + it.dur }.maxOfOrNull { it.row } ?: -1) + 1
            list.add(l)
        }
        val n = (list.maxOfOrNull { it.row } ?: -1) + 1
        return (0 until n).map { r ->
            val row = Row(EditedMediaItemSequence.Builder(setOf(C.TRACK_TYPE_AUDIO, C.TRACK_TYPE_VIDEO)))
            for (l in list.filter { it.row == r }.sortedBy { it.start }) {
                if (l.start - row.end > 40_000) { row.b.addGap(l.start - row.end); row.end = l.start }
                val turned = l.c.optInt("rot90") % 2 != 0
                val sw = max(1, if (turned) l.c.getInt("h") else l.c.getInt("w"))
                val sh = max(1, if (turned) l.c.getInt("w") else l.c.getInt("h"))
                val k = min(w.toFloat() / sw, h.toFloat() / sh)
                val holder = Holder(Look(l.c, row.end, l.dur))
                mine[l.c.getString("id")] = holder
                row.holders.add(holder)
                row.b.addItem(item(l.c, holder, max(2, (sw * k / 2).roundToInt() * 2), max(2, (sh * k / 2).roundToInt() * 2), null, l.inMs, l.outMs, l.dur, fps, export))
                row.end += l.dur
            }
            if (total - row.end > 40_000) row.b.addGap(total - row.end)
            row
        }
    }

    private class Place(private val a: Float, private val x: Float, private val y: Float, private val s: Float, private val deg: Float) : OverlaySettings {
        override fun getAlphaScale() = a
        override fun getBackgroundFrameAnchor(): Pair<Float, Float> = Pair.create(x, y)
        override fun getScale(): Pair<Float, Float> = Pair.create(s, s)
        override fun getRotationDegrees() = deg
    }

    /** Joins the rows. Input 0 is an invisible clock, then the rows from the top one down, then the main video. */
    private class Joiner(private val size: Size, private val rows: List<Row>) : VideoCompositorSettings {
        private val hidden = Place(0f, 0f, 0f, 1f, 0f)
        private val whole = Place(1f, 0f, 0f, 1f, 0f)
        override fun getOutputSize(inputSizes: List<Size>) = size
        override fun getOverlaySettings(inputId: Int, presentationTimeUs: Long): OverlaySettings {
            if (inputId == 0) return hidden
            val row = rows.getOrNull(inputId - 1) ?: return whole
            for (h in row.holders) {
                val l = h.look
                if (presentationTimeUs < l.startUs || presentationTimeUs >= l.startUs + l.durUs) continue
                val p = l.pose((presentationTimeUs - l.startUs) / 1e6f)
                return Place((p.a * l.alpha).coerceIn(0f, 1f), 2 * (l.ox + p.x), -2 * (l.oy + p.y), l.zoom * p.s, -(l.ang + Math.toDegrees(p.r.toDouble()).toFloat()))
            }
            return hidden
        }
    }

    /** A see-through picture as long as the video. It gives the joined video an even frame rate. */
    private fun clock(total: Long, fps: Int): EditedMediaItemSequence {
        val f = File(ctx.cacheDir, "clock.png")
        if (!f.exists()) f.outputStream().use { Bitmap.createBitmap(16, 16, Bitmap.Config.ARGB_8888).compress(Bitmap.CompressFormat.PNG, 100, it) }
        val mi = MediaItem.Builder().setUri(Uri.fromFile(f)).setMimeType(MimeTypes.IMAGE_PNG).setImageDurationMs(total / 1000).build()
        return EditedMediaItemSequence.Builder(setOf(C.TRACK_TYPE_VIDEO)).addItem(EditedMediaItem.Builder(mi).setDurationUs(total).setFrameRate(fps).build()).build()
    }

    private fun build(p: JSONObject, export: Boolean, fps: Int): Composition {
        val w = p.getInt("w")
        val h = p.getInt("h")
        val clips = p.getJSONArray("clips")
        val seq = EditedMediaItemSequence.Builder(setOf(C.TRACK_TYPE_AUDIO, C.TRACK_TYPE_VIDEO))
        var at = 0L
        var prev: JSONObject? = null
        var prevHolder: Holder? = null
        val mine: HashMap<String, Holder> = if (export) HashMap() else holders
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
            seq.addItem(item(c, holder, w, h, tail, inMs, outMs, durUs, fps, export))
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
            e.setEffects(Effects(audioFx(a, dur), emptyList()))
            t.b.addItem(e.build())
            t.end = start + dur
        }
        val over = p.optJSONArray("overlays")
        val fx = if (over != null && over.length() > 0) listOf<Effect>(OverFx((0 until over.length()).map { Over(over.getJSONObject(it)) })) else emptyList()
        val rows = rows(p, w, h, total, fps, export, mine)
        val video = if (rows.isEmpty()) listOf(seq.build()) else listOf(clock(total, fps)) + rows.reversed().map { it.b.build() } + seq.build()
        return Composition.Builder(video + tracks.map { it.b.build() })
            .apply { if (rows.isNotEmpty()) setVideoCompositorSettings(Joiner(Size(w, h), rows.reversed())) }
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

    var renew: () -> Unit = {}
    private var used = false            // a player has already drawn on this screen
    private var layered = false
    private var wantPlay = false        // kept even while there is no player for a moment
    private var listener: Player.Listener? = null
    private var retries = 0
    private var lastJson: String? = null
    private var lastAt = 0L

    fun load(json: String, atMs: Long) {
        lastJson = json; lastAt = atMs
        val p = JSONObject(json)
        if (p.getJSONArray("clips").length() == 0) { release(); return }
        // The player for several videos at once is another kind; it is only used when there are layers.
        val many = (p.optJSONArray("layers")?.length() ?: 0) > 0
        // With layers a new player is quicker and safer than changing the old one.
        if (player != null && (many || layered)) drop()
        layered = many
        val old = player
        if (old == null) { if (used && surface != null) renew(); used = true }
        val pl = old ?: CompositionPlayer.Builder(ctx).apply {
            if (many) setVideoGraphFactory(MultipleInputVideoGraph.Factory()) else experimentalSetEnableReplayableCache(true)
        }.build().also { n ->
            player = n
            val l = object : Player.Listener {
                override fun onPlaybackStateChanged(s: Int) { send(mapOf("ev" to "state", "s" to s)); if (s == Player.STATE_ENDED) { wantPlay = false; n.pause() } }
                override fun onIsPlayingChanged(b: Boolean) { send(mapOf("ev" to "playing", "on" to b, "ms" to n.currentPosition)); if (b) main.post(tick) }
                override fun onRenderedFirstFrame() { retries = 0; send(mapOf("ev" to "frame")) }
                override fun onPlayerError(e: PlaybackException) {
                    Log.e(TAG, "player", e)
                    // A busy phone can miss a deadline while the preview is rebuilt: start again quietly.
                    val j = lastJson
                    if (j != null && retries < 4 && e.errorCode != PlaybackException.ERROR_CODE_IO_FILE_NOT_FOUND && e.errorCode != PlaybackException.ERROR_CODE_IO_NO_PERMISSION) {
                        retries++
                        val at = lastAt
                        drop()
                        main.postDelayed({ if (player == null && lastJson === j) load(j, at) }, 350L * retries)
                        return
                    }
                    send(mapOf("ev" to "error", "msg" to (e.cause?.message ?: e.message)))
                    drop()
                }
            }
            n.addListener(l)
            listener = l
            surface?.let { n.setVideoSurface(it, surfaceSize) }
        }
        ProgPool.next()
        pl.setComposition(build(p, false, 30), max(0, atMs))
        pl.prepare()
        if (player !== pl) return           // it failed while it was being filled; a new one is on its way
        pl.playWhenReady = wantPlay
        waited = 0
        main.removeCallbacks(guard)
        main.postDelayed(guard, 1000)
    }

    /** The old player is told to go without being heard: a slow goodbye is not an error of the new one. */
    private fun drop() {
        val p = player ?: return
        player = null
        main.removeCallbacks(guard)
        listener?.let { p.removeListener(it) }
        listener = null
        runCatching { p.release() }.onFailure { Log.w(TAG, "release", it) }
    }

    /** Only looks changed (filter, colour, position...): no reload. */
    fun looks(json: String) {
        val p0 = JSONObject(json)
        for (c in listOf("clips", "layers").flatMap { k -> p0.optJSONArray(k)?.let { a -> (0 until a.length()).map { a.getJSONObject(it) } } ?: emptyList() }) {
            val h = holders[c.getString("id")] ?: continue
            h.look = Look(c, h.look.startUs, h.look.durUs)
        }
        val p = player ?: return
        if (p.isPlaying) return
        if (layered) p.seekTo(p.currentPosition) else runCatching { p.experimentalRedrawLastFrame() }.onFailure { p.seekTo(p.currentPosition) }
    }

    /** A decoder can lose a picture on a weak phone; the player then waits for ever. It is started again at the same place. */
    private var waited = 0
    private var rescues = 0
    private val guard = object : Runnable {
        override fun run() {
            val p = player ?: return
            if (p.playbackState != Player.STATE_BUFFERING) { waited = 0; if (p.isPlaying) rescues = 0 }
            else if (++waited > 8 + rescues * 8 && rescues < 3) {
                val j = lastJson
                val at = p.currentPosition
                Log.w(TAG, "preview was stuck at $at, starting again")
                rescues++
                waited = 0
                if (j != null) { drop(); load(j, at); return }
            }
            main.postDelayed(this, 1000)
        }
    }

    private val tick = object : Runnable {
        override fun run() {
            val p = player ?: return
            if (!p.isPlaying) return
            send(mapOf("ev" to "pos", "ms" to p.currentPosition))
            main.postDelayed(this, 16)
        }
    }

    fun play() { wantPlay = true; player?.let { if (it.playbackState == Player.STATE_ENDED) it.seekTo(0); it.play() } }
    fun pause() { wantPlay = false; player?.pause() }
    fun seek(ms: Long) { lastAt = ms; player?.seekTo(max(0, ms)) }
    fun scrub(on: Boolean) { runCatching { player?.setScrubbingModeEnabled(on) } }
    fun release() { lastJson = null; wantPlay = false; drop() }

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

    fun export(json: String, fps: Int, bitrate: Int, hevc: Boolean, name: String, plain: Boolean = false) {
        cancelExport()
        release()
        synchronized(tails) { tails.evictAll() }
        val out = File(ctx.cacheDir, "export.mp4").apply { delete() }
        val p = JSONObject(json)
        ProgPool.next()
        val t = Transformer.Builder(ctx)
            .setMaxDelayBetweenMuxerSamplesMs(60_000)   // a slow phone may need long for the first pictures of a transition
            .apply { if (plain) setAssetLoaderFactory(plainDecoders()) }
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
                    // Some phones cannot open several videos in the chip at once: do it again with the software decoder.
                    if (!plain && e.errorCode in 3000..3999) {
                        send(mapOf("ev" to "exportAgain"))
                        main.postDelayed({ export(json, fps, bitrate, hevc, name, true) }, 600)
                        return
                    }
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

    private fun plainDecoders() = DefaultAssetLoaderFactory(
        ctx, DefaultDecoderFactory.Builder(ctx).setMediaCodecSelector(MediaCodecSelector.PREFER_SOFTWARE).setEnableDecoderFallback(true).build(), Clock.DEFAULT, null,
    )

    fun cancelExport() { transformer?.cancel(); transformer = null }

    companion object { const val TAG = "ProCut" }
}
