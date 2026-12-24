package com.abhicreations.procut

import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * Takes steady noise (fan, wind, hiss) out of one channel.
 * The sound is cut into short overlapping pieces; for every pitch the quietest level of the last seconds is taken as noise and held back.
 * Output comes [DELAY] samples later than the input.
 */
class Clean(private val rate: Int, private val amount: Float) {
    private val win = FloatArray(N) { (0.5 - 0.5 * cos(2 * PI * it / N)).toFloat().let { w -> sqrt(w) } }
    private val inBuf = FloatArray(N)
    private val outBuf = FloatArray(N)
    private val re = FloatArray(N)
    private val im = FloatArray(N)
    private var pos = 0
    private val smooth = FloatArray(H)
    private val floor = FloatArray(H)
    private val cur = FloatArray(H)
    private val gains = FloatArray(H) { 1f }
    private var frames = 0
    private val span = max(8, (rate * 0.7 / HOP).toInt())   // pieces in one look for the quietest level
    private val past = Array(3) { FloatArray(H) { Float.MAX_VALUE } }
    private val cosT = FloatArray(N / 2) { cos(2 * PI * it / N).toFloat() }
    private val sinT = FloatArray(N / 2) { sin(2 * PI * it / N).toFloat() }

    fun run(x: Float): Float {
        inBuf[N - HOP + pos] = x
        val y = outBuf[pos]
        if (++pos == HOP) { pos = 0; piece() }
        return y
    }

    private fun piece() {
        for (i in 0 until N) { re[i] = inBuf[i] * win[i]; im[i] = 0f }
        fft(false)
        frames++
        for (k in 0 until H) {
            val p = re[k] * re[k] + im[k] * im[k]
            smooth[k] = if (frames == 1) p else smooth[k] * 0.82f + p * 0.18f
            cur[k] = if (frames % span == 1) smooth[k] else min(cur[k], smooth[k])
        }
        if (frames % span == 0) {
            for (k in 0 until H) { past[2][k] = past[1][k]; past[1][k] = past[0][k]; past[0][k] = cur[k] }
        }
        val low = 0.32f - 0.27f * amount          // never fully silent: that sounds unnatural
        val over = 1.5f + 2.2f * amount
        for (k in 0 until H) {
            floor[k] = min(cur[k], min(past[0][k], min(past[1][k], past[2][k])))
            val p = re[k] * re[k] + im[k] * im[k]
            val g = sqrt(max(0f, 1f - over * 1.9f * floor[k] / max(1e-12f, p * 0.5f + smooth[k] * 0.5f)))
            // open quickly for speech, close slowly
            gains[k] = if (g > gains[k]) gains[k] * 0.35f + g * 0.65f else gains[k] * 0.78f + g * 0.22f
        }
        for (k in 0 until H) {
            val g = max(low, (gains[max(0, k - 1)] + gains[k] * 2 + gains[min(H - 1, k + 1)]) / 4)
            re[k] *= g; im[k] *= g
            if (k in 1 until N / 2) { re[N - k] = re[k]; im[N - k] = -im[k] }
        }
        fft(true)
        System.arraycopy(outBuf, HOP, outBuf, 0, N - HOP)
        for (i in N - HOP until N) outBuf[i] = 0f
        for (i in 0 until N) outBuf[i] += re[i] * win[i] * 0.5f      // 4 overlaps of a squared window add up to 2
        System.arraycopy(inBuf, HOP, inBuf, 0, N - HOP)
    }

    private fun fft(back: Boolean) {
        var j = 0
        for (i in 1 until N) {
            var bit = N shr 1
            while (j and bit != 0) { j = j xor bit; bit = bit shr 1 }
            j = j xor bit
            if (i < j) { val a = re[i]; re[i] = re[j]; re[j] = a; val b = im[i]; im[i] = im[j]; im[j] = b }
        }
        var len = 2
        while (len <= N) {
            val half = len / 2
            val step = N / len
            var i = 0
            while (i < N) {
                for (k in 0 until half) {
                    val c = cosT[k * step]
                    val s = if (back) sinT[k * step] else -sinT[k * step]
                    val a = i + k
                    val b = a + half
                    val xr = re[b] * c - im[b] * s
                    val xi = re[b] * s + im[b] * c
                    re[b] = re[a] - xr; im[b] = im[a] - xi
                    re[a] += xr; im[a] += xi
                }
                i += len
            }
            len = len shl 1
        }
        if (back) for (i in 0 until N) { re[i] /= N; im[i] /= N }
    }

    companion object {
        const val N = 2048
        const val HOP = N / 4
        const val H = N / 2 + 1
        const val DELAY = N
    }
}
