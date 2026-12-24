package com.abhicreations.procut

import org.json.JSONObject
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.math.tanh

/** A sound that was read into a plain file: 16 bit, two sides. */
class Raw(val file: File, val rate: Int) {
    val frames: Long = file.length() / 4
    val ms get() = frames * 1000 / rate
}

/**
 * The audio studio's sound path. The same steps run while listening and while saving, so what is heard is what is saved.
 * Settings (JSON): segs [[fromMs,toMs,backwards]], gain, fadeIn, fadeOut (ms), nr 0..1, gate 0..1, voice (effect number), pitch (half tones),
 * speed, eq [10 values in dB], press 0..1, echo 0..1, echoMs, room 0..1, roomSize 0..1, pan -1..1, wide 0..2, bedVol, bedAt, duck 0..1.
 */
class Chain(private val src: Raw, private val bed: Raw?, private var j: JSONObject) {
    val rate = src.rate
    private class Seg(val a: Long, val b: Long, val back: Boolean)
    private var segs = emptyList<Seg>()
    private var len = 0L                    // frames before speed
    private val f = RandomAccessFile(src.file, "r")
    private val g = bed?.let { RandomAccessFile(it.file, "r") }
    private var speed = 1f
    private var pitch = 1f
    var total = 0L; private set             // frames that come out
    private var inAt = 0L
    private var outAt = 0L
    var auto = 1f                           // evens the loudness out; measured before saving

    private var stretch: Stretch? = null
    private var clean: Array<Clean>? = null
    private var cleanAmount = -1f
    private var voices: Array<Sound.Voice>? = null
    private var voice = 0
    private var eq: List<Array<Sound.Eq>> = emptyList()
    private var env = 0f
    private var gateGain = 1f
    private var duckEnv = 0f
    private var frame = 0L
    private var echoL = FloatArray(1)
    private var echoR = FloatArray(1)
    private var echoAt = 0
    private val hall = Array(2) { s -> Hall(rate, s) }

    init { set(j) }

    private fun d(k: String, x: Double = 0.0) = j.optDouble(k, x).toFloat()

    /** New settings; the sound goes on from the same place. */
    fun set(n: JSONObject) {
        val same = segs.isNotEmpty() && n.optJSONArray("segs").toString() == j.optJSONArray("segs").toString() && n.optDouble("speed", 1.0) == j.optDouble("speed", 1.0) && n.optDouble("pitch") .let { if (it.isNaN()) 0.0 else it } == j.optDouble("pitch").let { if (it.isNaN()) 0.0 else it }
        j = n
        if (!same) {
            val a = n.optJSONArray("segs")
            segs = if (a == null) listOf(Seg(0, src.frames, false)) else (0 until a.length()).map { a.getJSONArray(it) }.map {
                Seg((it.getDouble(0) * rate / 1000).toLong().coerceIn(0, src.frames), (it.getDouble(1) * rate / 1000).toLong().coerceIn(0, src.frames), it.optBoolean(2))
            }.filter { it.b > it.a }
            len = segs.sumOf { it.b - it.a }
            speed = d("speed", 1.0).coerceIn(0.5f, 2f)
            pitch = 2f.pow(d("pitch") / 12f)
            total = (len / speed).toLong()
            seek(min(outAt, total))
        }
        val nr = d("nr")
        if (nr != cleanAmount) { cleanAmount = nr; clean = if (nr > 0.01f) Array(2) { Clean(rate, nr) } else null }
        val v = n.optInt("voice")
        if (v != voice || voices == null) { voice = v; voices = Array(2) { Sound.Voice(v, rate, it) } }
        val e = n.optJSONArray("eq")
        eq = buildList {
            if (n.optBoolean("low")) repeat(2) { add(Array(2) { Sound.Eq.pass(rate, 85f, true) }) }
            if (e != null) for (i in 0 until min(10, e.length())) { val db = e.getDouble(i).toFloat(); if (abs(db) > 0.1f && HZ[i] < rate * 0.45f) add(Array(2) { Sound.Eq.peak(rate, HZ[i], db) }) }
        }
        val el = max(1, (d("echoMs", 280.0) * rate / 1000).toInt())
        if (el != echoL.size) { echoL = FloatArray(el); echoR = FloatArray(el); echoAt = 0 }
    }

    /** Goes to a place in the finished sound. The steps before it are run silently for a moment, so that nothing starts cold. */
    fun seek(to: Long) {
        val pre = min(to, (if (d("nr") > 0.01f) 2L else 0L) * rate)
        outAt = to - pre
        inAt = (outAt * speed.toDouble()).toLong()
        frame = outAt
        stretch = if (speed != 1f || pitch != 1f) Stretch(rate, speed, pitch) else null
        cleanAmount = -1f
        val nr = d("nr")
        cleanAmount = nr
        clean = if (nr > 0.01f) Array(2) { Clean(rate, nr) } else null
        lateLeft = if (clean != null) Clean.DELAY else 0
        echoL.fill(0f); echoR.fill(0f)
        var left = pre
        val t = FloatArray(BLOCK * 2)
        while (left > 0) { val n = pull(t, min(left, BLOCK.toLong()).toInt()); if (n <= 0) break; left -= n }
    }

    private var lateLeft = 0
    val at get() = outAt

    private val bytes = ByteBuffer.allocate(BLOCK * 4).order(ByteOrder.LITTLE_ENDIAN)

    /** Reads the cut sound; silence after its end. */
    private fun read(o: FloatArray, n: Int) {
        var done = 0
        while (done < n) {
            var p = inAt
            val s = segs.firstOrNull { x -> if (p < x.b - x.a) true else { p -= x.b - x.a; false } }
            if (s == null) { java.util.Arrays.fill(o, done * 2, n * 2, 0f); inAt += n - done; return }
            val m = min((n - done).toLong(), s.b - s.a - p).toInt()
            val from = if (s.back) s.b - p - m else s.a + p
            f.seek(from * 4)
            f.readFully(bytes.array(), 0, m * 4)
            for (i in 0 until m) {
                val k = if (s.back) m - 1 - i else i
                // two milliseconds of softness at every cut, so that no click is heard
                val edge = min(p + i, s.b - s.a - 1 - p - i)
                val w = if (edge < rate / 500 && (s.a > 0 || p + i > s.b - s.a - rate / 400)) edge * 500f / rate else 1f
                o[(done + i) * 2] = bytes.getShort(k * 4) / 32768f * w
                o[(done + i) * 2 + 1] = bytes.getShort(k * 4 + 2) / 32768f * w
            }
            done += m
            inAt += m
        }
    }

    private fun source(o: FloatArray, n: Int) { val s = stretch; if (s == null) read(o, n) else s.pull(o, n) { b, m -> read(b, m) } }

    /** The next finished samples, left and right in turn. Returns how many, 0 at the end. */
    fun pull(o: FloatArray, want: Int): Int {
        val n = min(want.toLong(), total - outAt).toInt()
        if (n <= 0) return 0
        clean?.let { c ->
            if (lateLeft > 0) {
                val t = FloatArray(BLOCK * 2)
                while (lateLeft > 0) { val m = min(BLOCK, lateLeft); source(t, m); for (i in 0 until m) { c[0].run(t[2 * i]); c[1].run(t[2 * i + 1]) }; lateLeft -= m }
            }
        }
        source(o, n)
        val c = clean
        val v = voices!!
        val gain = d("gain", 1.0) * auto
        val fi = d("fadeIn") * rate / 1000; val fo = d("fadeOut") * rate / 1000
        val gate = d("gate"); val press = d("press")
        val echo = d("echo"); val room = d("room"); val size = d("roomSize", 0.5)
        val pan = d("pan"); val wide = d("wide", 1.0)
        val pl = if (pan > 0) 1 - pan else 1f; val pr = if (pan < 0) 1 + pan else 1f
        val thr = 0.5f * 10f.pow(-press * 1.1f)
        val make = 1f + press * 2.2f
        val up = exp(-1f / (0.004f * rate)); val down = exp(-1f / (0.14f * rate))
        for (i in 0 until n) {
            var l = o[2 * i]; var r = o[2 * i + 1]
            if (c != null) { l = c[0].run(l); r = c[1].run(r) }
            if (gate > 0.01f) {
                val a = max(abs(l), abs(r))
                env = if (a > env) a else env * down
                val open = if (env > 0.002f + gate * 0.035f) 1f else 0.04f
                gateGain += (open - gateGain) * (if (open > gateGain) 0.004f else 0.0004f)
                l *= gateGain; r *= gateGain
            }
            if (voice != 0) { l = v[0].run(l, frame); r = v[1].run(r, frame) }
            for (e in eq) { l = e[0].run(l); r = e[1].run(r) }
            if (press > 0.01f) {
                val a = max(abs(l), abs(r))
                comp = if (a > comp) a + (comp - a) * up else a + (comp - a) * down
                val k = if (comp > thr) (thr / comp).pow(0.72f) else 1f
                l *= k * make; r *= k * make
            }
            if (echo > 0.01f) {
                val a = echoL[echoAt]; val b = echoR[echoAt]
                echoL[echoAt] = l + a * (0.25f + echo * 0.4f); echoR[echoAt] = r + b * (0.25f + echo * 0.4f)
                if (++echoAt >= echoL.size) echoAt = 0
                l += a * echo * 0.7f; r += b * echo * 0.7f
            }
            if (room > 0.01f) { val m = (l + r) * 0.5f; val a = hall[0].run(m, size); val b = hall[1].run(m, size); l = l * (1 - room * 0.35f) + a * room; r = r * (1 - room * 0.35f) + b * room }
            if (wide != 1f) { val m = (l + r) / 2; val s = (l - r) / 2 * wide; l = m + s; r = m - s }
            var k = gain
            if (fi > 1 && frame < fi) k *= frame / fi
            if (fo > 1 && total - frame < fo) k *= ((total - frame) / fo).coerceIn(0f, 1f)
            o[2 * i] = l * k * pl; o[2 * i + 1] = r * k * pr
            frame++
        }
        if (bed != null && g != null) mixBed(o, n, bed, g, fi, fo)
        for (i in 0 until 2 * n) o[i] = soft(o[i])
        outAt += n
        return n
    }

    private var comp = 0f
    private var bedBuf = FloatArray(0)
    private val bedBytes = ByteBuffer.allocate(BLOCK * 4 * 5).order(ByteOrder.LITTLE_ENDIAN)

    /** Music under the voice: begins again when it ends, and steps back while somebody speaks. */
    private fun mixBed(o: FloatArray, n: Int, b: Raw, g: RandomAccessFile, fi: Float, fo: Float) {
        val vol = d("bedVol", 0.35)
        val duck = d("duck", 0.5)
        val step = b.rate.toDouble() / rate
        val first = d("bedAt") * b.rate / 1000
        val rise = exp(-1f / (0.02f * rate)); val fall = exp(-1f / (0.35f * rate))
        val start = first + outAt * step
        val need = (n * step).toInt() + 3
        if (bedBuf.size < need * 2) bedBuf = FloatArray(need * 2)
        var got = 0
        var p = start.toLong() % b.frames
        while (got < need) {
            val m = min((need - got).toLong(), b.frames - p).toInt()
            g.seek(p * 4); g.readFully(bedBytes.array(), 0, m * 4)
            for (i in 0 until 2 * m) bedBuf[got * 2 + i] = bedBytes.getShort(i * 2) / 32768f
            got += m; p = 0
        }
        val off = start - start.toLong()
        for (i in 0 until n) {
            val a = max(abs(o[2 * i]), abs(o[2 * i + 1]))
            duckEnv = if (a > duckEnv) a + (duckEnv - a) * rise else a + (duckEnv - a) * fall
            var k = vol * (1 - duck * min(1f, duckEnv * 5))
            val at = outAt + i
            if (fi > 1 && at < fi) k *= at / fi
            if (fo > 1 && total - at < fo) k *= (total - at) / fo
            val x = off + i * step; val q = x.toInt(); val w = (x - q).toFloat()
            o[2 * i] += (bedBuf[2 * q] * (1 - w) + bedBuf[2 * q + 2] * w) * k
            o[2 * i + 1] += (bedBuf[2 * q + 1] * (1 - w) + bedBuf[2 * q + 3] * w) * k
        }
    }

    private fun soft(x: Float): Float { val a = abs(x); return if (a <= 0.88f) x else (if (x < 0) -1 else 1) * (0.88f + 0.11f * tanh((a - 0.88f) / 0.11f)) }

    fun close() { f.close(); g?.close() }

    /** Changes speed and pitch apart from each other: pieces of the sound are laid over one another where their waves agree. */
    private class Stretch(private val rate: Int, speed: Float, private val pitch: Float) {
        private val hop = (rate * 0.022).toInt()             // out
        private val over = (rate * 0.010).toInt()
        private val look = (rate * 0.009).toInt()
        private val go = hop * (speed / pitch).toDouble()     // in, before the pitch step
        private var buf = FloatArray(0)
        private var base = 0L                                 // the frame at buf[0]
        private var fill = 0
        private var pos = 0.0
        private var next = -1L
        private val tail = FloatArray(over * 2)
        private var out = FloatArray(0)
        private var outN = 0
        private var frac = 0.0

        private fun need(to: Long, read: (FloatArray, Int) -> Unit) {
            while (base + fill < to) {
                val keep = max(0L, min(pos.toLong(), if (next < 0) Long.MAX_VALUE else next) - look - 8 - base).toInt().coerceAtMost(fill)
                if (keep > rate) { System.arraycopy(buf, keep * 2, buf, 0, (fill - keep) * 2); fill -= keep; base += keep }
                if (buf.size < (fill + BLOCK) * 2) buf = buf.copyOf(max(buf.size * 2, (fill + BLOCK) * 2))
                val t = FloatArray(BLOCK * 2); read(t, BLOCK)
                System.arraycopy(t, 0, buf, fill * 2, BLOCK * 2); fill += BLOCK
            }
        }

        private fun piece(read: (FloatArray, Int) -> Unit) {
            var a = pos.toLong()
            need(a + hop + over + look + 8, read)
            if (next >= 0) {
                need(next + over + 8, read)
                var best = a; var top = -1e9f
                var d = -look
                while (d <= look) {
                    val s = a + d
                    if (s >= base) {
                        var x = 0f; var e = 1e-6f
                        val p = ((s - base) * 2).toInt(); val q = ((next - base) * 2).toInt()
                        var i = 0
                        while (i < over * 2) { val u = buf[p + i] + buf[p + i + 1]; x += u * (buf[q + i] + buf[q + i + 1]); e += u * u; i += 8 }
                        val m = x / sqrt(e)
                        if (m > top) { top = m; best = s }
                    }
                    d += 4
                }
                a = best
            }
            val p = ((a - base) * 2).toInt()
            if (out.size < (outN + hop) * 2) out = out.copyOf(max(out.size * 2, (outN + hop) * 2))
            for (i in 0 until hop) for (c in 0..1) {
                val x = buf[p + i * 2 + c]
                out[(outN + i) * 2 + c] = if (next >= 0 && i < over) { val w = i.toFloat() / over; tail[i * 2 + c] * (1 - w) + x * w } else x
            }
            for (i in 0 until over * 2) tail[i] = buf[p + hop * 2 + i]
            outN += hop
            next = a + hop
            pos += go
        }

        fun pull(o: FloatArray, n: Int, read: (FloatArray, Int) -> Unit) {
            val want = (frac + n * pitch.toDouble()).toInt() + 3
            while (outN < want) piece(read)
            for (i in 0 until n) {
                val x = frac + i * pitch.toDouble(); val q = x.toInt(); val w = (x - q).toFloat()
                for (c in 0..1) {
                    val a = out[max(0, q - 1) * 2 + c]; val b = out[q * 2 + c]; val d = out[(q + 1) * 2 + c]; val e = out[(q + 2) * 2 + c]
                    o[i * 2 + c] = b + 0.5f * w * (d - a + w * (2 * a - 5 * b + 4 * d - e + w * (3 * (b - d) + e - a)))
                }
            }
            val end = frac + n * pitch.toDouble()
            val used = max(0, end.toInt() - 1)
            System.arraycopy(out, used * 2, out, 0, (outN - used) * 2)
            outN -= used; frac = end - used
        }
    }

    /** A room: eight combs and four all-pass steps for each side (the public domain Freeverb design). */
    private class Hall(rate: Int, side: Int) {
        private val k = rate / 44100f
        private val c = intArrayOf(1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617).map { FloatArray(((it + side * 23) * k).toInt()) }.toTypedArray()
        private val p = intArrayOf(556, 441, 341, 225).map { FloatArray(((it + side * 23) * k).toInt()) }.toTypedArray()
        private val ci = IntArray(8); private val pi = IntArray(4); private val lp = FloatArray(8)
        fun run(x: Float, size: Float): Float {
            var s = 0f
            val fb = 0.70f + size * 0.28f
            for (i in 0..7) { val b = c[i]; val o = b[ci[i]]; lp[i] = o * 0.75f + lp[i] * 0.25f; b[ci[i]] = x * 0.03f + lp[i] * fb; if (++ci[i] == b.size) ci[i] = 0; s += o }
            for (i in 0..3) { val b = p[i]; val o = b[pi[i]]; val v = s + o * 0.5f; b[pi[i]] = v; if (++pi[i] == b.size) pi[i] = 0; s = o - s * 0.5f }
            return s * 1.9f
        }
    }

    companion object {
        const val BLOCK = 1024
        val HZ = floatArrayOf(31f, 62f, 125f, 250f, 500f, 1000f, 2000f, 4000f, 8000f, 16000f)

        /** How much louder the sound may be: brought to the level of finished music, never over the top. */
        fun even(c: Chain, quick: Boolean = false): Float {
            c.auto = 1f
            // before listening, twelve seconds from the middle are enough
            var left = if (quick) 12L * c.rate else Long.MAX_VALUE
            c.seek(if (quick) max(0L, c.total / 2 - 6L * c.rate) else 0L)
            val t = FloatArray(BLOCK * 2)
            val block = ArrayList<Double>()
            var e = 0.0; var m = 0; var peak = 0f
            while (true) {
                if (left <= 0) break
                val n = c.pull(t, BLOCK); if (n <= 0) break
                left -= n
                for (i in 0 until 2 * n) { e += t[i] * t[i]; peak = max(peak, abs(t[i])) }
                m += 2 * n
                if (m >= c.rate * 2 * 4 / 10) { block.add(e / m); e = 0.0; m = 0 }
            }
            if (block.isEmpty()) block.add(e / max(1, m))
            val loud = block.filter { 10 * log10(it + 1e-12) > -50 }
            if (loud.isEmpty() || peak < 1e-4f) return 1f
            val rms = sqrt(loud.average()).toFloat()
            return min(0.19f / rms, 1.5f * 0.95f / peak).coerceIn(0.2f, 12f)
        }
    }
}
