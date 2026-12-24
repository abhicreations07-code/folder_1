package com.abhicreations.procut

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * Finds the parts of a song that suit a ringtone. A good part comes again in the song (the chorus),
 * is louder than the rest, and starts on a beat. Plain listening rules, worked out on the phone.
 */
object Parts {
    class Part(val from: Int, val to: Int, val peak: Float, val score: Float)

    private const val N = 4096
    private const val STEP = 0.2   // seconds between two pictures of the sound

    fun find(x: FloatArray, rate: Int, lenMs: Int, most: Int): List<Part> {
        val total = (x.size * 1000L / rate).toInt()
        fun peak(a: Int, b: Int): Float {
            var m = 0f
            for (i in (a.toLong() * rate / 1000).toInt() until min(x.size, (b.toLong() * rate / 1000).toInt())) m = max(m, abs(x[i]))
            return m
        }
        if (total < 3000) return listOf(Part(0, total, peak(0, total), 1f))
        if (total <= lenMs + 4000) return listOf(Part(0, min(total, lenMs), peak(0, min(total, lenMs)), 1f))

        val hop = (rate * STEP).toInt()
        val n = (x.size - N) / hop + 1
        val tone = Array(n) { FloatArray(12) }
        val loud = FloatArray(n)
        val re = FloatArray(N)
        val im = FloatArray(N)
        val win = FloatArray(N) { (0.5 - 0.5 * cos(2 * PI * it / N)).toFloat() }
        val note = IntArray(N / 2) { k ->
            val hz = k.toDouble() * rate / N
            if (hz < 110 || hz > 3500) -1 else Math.floorMod((12 * ln(hz / 440) / ln(2.0)).roundToInt(), 12)
        }
        for (f in 0 until n) {
            var e = 0f
            for (i in 0 until N) { val v = x[f * hop + i]; e += v * v; re[i] = v * win[i]; im[i] = 0f }
            loud[f] = sqrt(e / N)
            fft(re, im)
            val c = tone[f]
            for (k in 1 until N / 2) if (note[k] >= 0) c[note[k]] += sqrt(sqrt(re[k] * re[k] + im[k] * im[k]))
            val mean = c.average().toFloat()
            var s = 1e-6f
            for (k in 0..11) { c[k] -= mean; s += c[k] * c[k] }
            s = sqrt(s)
            for (k in 0..11) c[k] /= s
        }
        val w = (lenMs / 1000.0 / STEP).toInt()
        val last = n - min(w, n - 1)
        val lp = FloatArray(n + 1)
        for (i in 0 until n) lp[i + 1] = lp[i] + loud[i]
        fun level(a: Int, b: Int): Float { val p = a.coerceIn(0, n - 1); val q = b.coerceIn(p + 1, n); return (lp[q] - lp[p]) / (q - p) }

        // How well this part matches some other place in the song.
        val m = min(w, (15 / STEP).toInt())
        val again = FloatArray(last)
        for (lag in m until n - m) {
            var s = 0f
            for (i in 0 until n - lag) {
                s += dot(tone[i], tone[i + lag])
                if (i >= m) s -= dot(tone[i - m], tone[i - m + lag])
                if (i >= m - 1) {
                    val at = i - m + 1
                    if (at < last) again[at] = max(again[at], s / m)
                    if (at + lag < last) again[at + lag] = max(again[at + lag], s / m)
                }
            }
        }
        val near = (3 / STEP).toInt()
        val a = rank(FloatArray(last) { again[it] })
        val b = rank(FloatArray(last) { level(it, it + w) })
        val c = rank(FloatArray(last) { level(it, it + near) / (level(it - near, it) + 0.01f) })
        val score = FloatArray(last) { 0.4f * a[it] + 0.4f * b[it] + 0.2f * c[it] }

        val out = ArrayList<Part>()
        val free = BooleanArray(last) { true }
        while (out.size < most) {
            val i = (0 until last).filter { free[it] }.maxByOrNull { score[it] } ?: break
            if (out.isNotEmpty() && score[i] < 0.42f) break
            for (k in max(0, i - w * 3 / 5)..min(last - 1, i + w * 3 / 5)) free[k] = false
            val from = beat(x, rate, (i * STEP * 1000).toInt())
            val to = quiet(x, rate, min(total, from + lenMs), total)
            out.add(Part(from, to, peak(from, to), score[i]))
        }
        return out
    }

    private fun dot(a: FloatArray, b: FloatArray): Float { var s = 0f; for (k in 0..11) s += a[k] * b[k]; return s }

    /** 0 for the lowest value, 1 for the highest. */
    private fun rank(v: FloatArray): FloatArray {
        val r = FloatArray(v.size)
        v.indices.sortedBy { v[it] }.forEachIndexed { k, i -> r[i] = k / max(1f, v.size - 1f) }
        return r
    }

    private fun energy(x: FloatArray, rate: Int, ms: Int, len: Int): Float {
        val a = (ms.toLong() * rate / 1000).toInt().coerceIn(0, x.size)
        val b = min(x.size, a + len * rate / 1000)
        var s = 1e-9f
        for (i in a until b) s += x[i] * x[i]
        return s / max(1, b - a)
    }

    /** The strongest beat within 1.2 s, minus a breath so that its start is not cut. */
    private fun beat(x: FloatArray, rate: Int, at: Int): Int {
        if (at < 400) return 0
        var best = at
        var most = -1f
        var t = max(60, at - 1200)
        while (t < at + 1200) {
            val e = energy(x, rate, t, 40)
            val rise = ln((e + 1e-5f) / (energy(x, rate, t - 60, 60) + 1e-5f)) * sqrt(e)
            if (rise > most) { most = rise; best = t }
            t += 10
        }
        return max(0, best - 25)
    }

    /** The quietest moment within 1.5 s of the wanted end. */
    private fun quiet(x: FloatArray, rate: Int, at: Int, total: Int): Int {
        var best = at
        var low = Float.MAX_VALUE
        var t = at - 1500
        while (t <= min(total - 80, at + 700)) {
            val e = energy(x, rate, t, 80)
            if (e < low) { low = e; best = t }
            t += 20
        }
        return best
    }

    fun fft(re: FloatArray, im: FloatArray) {
        val n = re.size
        var j = 0
        for (i in 1 until n) {
            var bit = n shr 1
            while (j and bit != 0) { j = j xor bit; bit = bit shr 1 }
            j = j or bit
            if (i < j) { val t = re[i]; re[i] = re[j]; re[j] = t; val u = im[i]; im[i] = im[j]; im[j] = u }
        }
        var len = 2
        while (len <= n) {
            val h = len / 2
            val wr = FloatArray(h) { cos(2 * PI * it / len).toFloat() }
            val wi = FloatArray(h) { -sin(2 * PI * it / len).toFloat() }
            var i = 0
            while (i < n) {
                for (k in 0 until h) {
                    val p = i + k + h
                    val r = re[p] * wr[k] - im[p] * wi[k]
                    val q = re[p] * wi[k] + im[p] * wr[k]
                    re[p] = re[i + k] - r; im[p] = im[i + k] - q
                    re[i + k] += r; im[i + k] += q
                }
                i += len
            }
            len = len shl 1
        }
    }
}
