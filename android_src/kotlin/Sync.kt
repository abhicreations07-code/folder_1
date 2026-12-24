package com.abhicreations.procut

import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/**
 * Finds where a song is playing in a video, from what the microphone heard. Then the clean song can be
 * put exactly under the lips. The two sounds are laid over each other at every possible place; where the
 * same waves meet, the match stands far above everything else, even through room echo and noise.
 */
object Sync {
    /** songMs: the place in the song that is heard at the first moment of the video. sure: how far the match stands out; 8 or more is certain. */
    class Hit(val songMs: Double, val sure: Double)

    private const val BIN = 11          // 2 ms at 5512 per second
    private const val PIECE = 6         // seconds; short pieces, because two clocks never run exactly alike

    fun find(video: FloatArray, song: FloatArray, rate: Int): Hit? {
        val r = rate / 2.0
        val v = half(video)
        val s = half(song)
        val len = min(v.size, (PIECE * r).toInt())
        if (len < r * 1.5 || s.size < r * 1.5) return null
        var size = 1
        while (size < s.size + len) size = size shl 1
        val mask = size - 1

        val sr = FloatArray(size)
        val si = FloatArray(size)
        s.copyInto(sr)
        Parts.fft(sr, si)
        flat(sr, si, r)

        // Up to eight pieces spread over the video, each one a full search.
        val count = (v.size / len).coerceIn(1, 8)
        val off = v.size                                   // places before the song begins are negative
        val bins = FloatArray((s.size + off) / BIN + 2)
        val best = IntArray(bins.size)                     // the exact place inside each bin, from its strongest piece
        val top = FloatArray(bins.size)
        val now = FloatArray(bins.size)
        val vr = FloatArray(size)
        val vi = FloatArray(size)
        for (c in 0 until count) {
            val at = if (count == 1) (v.size - len) / 2 else ((v.size - len).toLong() * c / (count - 1)).toInt()
            vr.fill(0f); vi.fill(0f)
            v.copyInto(vr, 0, at, at + len)
            Parts.fft(vr, vi)
            flat(vr, vi, r)
            for (k in 0 until size) {
                val a = sr[k] * vr[k] + si[k] * vi[k]
                val b = si[k] * vr[k] - sr[k] * vi[k]
                vr[k] = a; vi[k] = b
            }
            Parts.fft(vi, vr)                              // backwards: the same transform with the parts swapped
            var e = 0.0
            for (l in -len until s.size) { val x = vr[l and mask]; e += x * x }
            val rms = sqrt(e / (s.size + len)).toFloat() + 1e-12f
            for (l in -len until s.size) {
                val x = abs(vr[l and mask]) / rms
                val p = l - at + off                       // where the video's first moment would be in the song
                val b = p / BIN
                if (p < 0 || b >= bins.size) continue
                if (x > top[b]) { top[b] = x; best[b] = p }
                if (x > now[b]) now[b] = x
            }
            for (b in bins.indices) { bins[b] += now[b] * now[b] }
            now.fill(0f)
        }
        var hit = 0
        for (b in 1 until bins.size - 1) if (bins[b] > bins[hit]) hit = b
        var other = 0f
        val far = (r * 0.03 / BIN).toInt()
        for (b in bins.indices) if (abs(b - hit) > far && bins[b] > other) other = bins[b]
        // The straight sound comes first and its echoes from the walls after it: take the first strong one.
        val room = (r * 0.06 / BIN).toInt()
        for (b in min(bins.size - 1, hit + room) downTo hit + 1) if (bins[b] > bins[hit] * 0.3f && bins[b] >= 25f * count) { hit = b; break }
        val sure = sqrt(bins[hit] / count).toDouble()
        return Hit((best[hit] - off) * 1000.0 / r, if (bins[hit] > other * 1.15f) sure else min(sure, 5.0))
    }

    private fun half(x: FloatArray) = FloatArray(x.size / 2) { (x[2 * it] + x[2 * it + 1]) / 2 }

    /** Makes all pitches between 150 and 2400 Hz equally strong, so the bass does not decide. */
    private fun flat(re: FloatArray, im: FloatArray, r: Double) {
        val n = re.size
        val h = n / 2
        val wide = max(1, (40 * n / r).toInt())
        val sum = DoubleArray(h + 1)
        for (k in 0 until h) sum[k + 1] = sum[k] + sqrt(re[k] * re[k] + im[k] * im[k])
        val lo = (150 * n / r).toInt()
        val hi = (2400 * n / r).toInt()
        re[0] = 0f; im[0] = 0f; re[h] = 0f; im[h] = 0f
        for (k in 1 until h) {
            val g = if (k in lo..hi) { val a = max(0, k - wide); val b = min(h, k + wide); ((b - a) / (sum[b] - sum[a] + 1e-9)).toFloat() } else 0f
            re[k] *= g; im[k] *= g; re[n - k] *= g; im[n - k] *= g
        }
    }
}
