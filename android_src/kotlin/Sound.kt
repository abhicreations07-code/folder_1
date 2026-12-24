@file:androidx.annotation.OptIn(androidx.media3.common.util.UnstableApi::class)

package com.abhicreations.procut

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.AudioProcessor.AudioFormat
import androidx.media3.common.audio.AudioProcessor.StreamMetadata
import androidx.media3.common.audio.BaseAudioProcessor
import androidx.media3.common.audio.SonicAudioProcessor
import java.nio.ByteBuffer
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.math.tanh

/** Volume, fades and sound effects. Loud sound is rounded off softly, so 300% does not crackle. */
class Sound(private val volume: Float, private val inUs: Long, private val outUs: Long, private val durUs: Long, private val fx: Int) : BaseAudioProcessor() {
    private var rate = 44100
    private var ch = 2
    private var frame = 0L
    private var fxs: Array<Voice> = emptyArray()

    override fun onConfigure(inputAudioFormat: AudioFormat): AudioFormat {
        if (inputAudioFormat.encoding != C.ENCODING_PCM_16BIT && inputAudioFormat.encoding != C.ENCODING_PCM_FLOAT)
            throw AudioProcessor.UnhandledAudioFormatException(inputAudioFormat)
        return inputAudioFormat
    }

    override fun onFlush(streamMetadata: StreamMetadata) {
        if (inputAudioFormat == AudioFormat.NOT_SET) return
        rate = inputAudioFormat.sampleRate
        ch = inputAudioFormat.channelCount
        frame = streamMetadata.positionOffsetUs * rate / 1_000_000
        fxs = Array(ch) { Voice(fx, rate, it) }
    }

    private fun gain(us: Long): Float {
        var g = volume
        if (inUs > 1000 && us < inUs) g *= us.toFloat() / inUs
        if (outUs > 1000 && us > durUs - outUs) g *= ((durUs - us).toFloat() / outUs).coerceIn(0f, 1f)
        return g
    }

    private fun soft(x: Float): Float {
        val a = abs(x)
        if (a <= 0.85f) return x
        return (if (x < 0) -1 else 1) * (0.85f + 0.15f * tanh((a - 0.85f) / 0.15f))
    }

    override fun queueInput(inputBuffer: ByteBuffer) {
        if (!inputBuffer.hasRemaining()) return
        val out = replaceOutputBuffer(inputBuffer.remaining())
        val float = inputAudioFormat.encoding == C.ENCODING_PCM_FLOAT
        while (inputBuffer.hasRemaining()) {
            val g = gain(frame * 1_000_000 / rate)
            for (c in 0 until ch) {
                val x = if (float) inputBuffer.float else inputBuffer.short / 32768f
                val y = soft((if (fx == 0) x else fxs[c].run(x, frame)) * g)
                if (float) out.putFloat(y) else out.putShort((y * 32767f).toInt().toShort())
            }
            frame++
        }
        out.flip()
    }

    /** One speaker side of an effect. */
    private class Voice(private val fx: Int, private val rate: Int, private val side: Int) {
        private val delays: Array<FloatArray> = when (fx) {
            1 -> arrayOf(FloatArray((rate * 0.30).toInt()))
            2 -> intArrayOf(1557, 1617, 1491, 1422, 225, 556).map { FloatArray(((it + side * 23) * (rate / 44100f)).toInt()) }.toTypedArray()
            else -> emptyArray()
        }
        private val at = IntArray(delays.size)
        private val low = FloatArray(6)
        private val eq: List<Eq> = when (fx) {
            3 -> listOf(Eq.shelf(rate, 130f, 11f))
            4 -> listOf(Eq.pass(rate, 110f, true), Eq.peak(rate, 3000f, 6f))
            5 -> listOf(Eq.pass(rate, 450f, true), Eq.pass(rate, 450f, true), Eq.pass(rate, 2900f, false), Eq.pass(rate, 2900f, false))
            9 -> listOf(Eq.pass(rate, 480f, false), Eq.pass(rate, 480f, false))
            else -> emptyList()
        }

        fun run(x: Float, n: Long): Float {
            var y = x
            for (e in eq) y = e.run(y)
            when (fx) {
                1 -> { val d = delays[0]; val o = d[at[0]]; d[at[0]] = x + o * 0.42f; at[0] = (at[0] + 1) % d.size; y = x + o * 0.55f }
                2 -> {
                    var s = 0f
                    for (i in 0..3) { val d = delays[i]; val o = d[at[i]]; low[i] = o * 0.75f + low[i] * 0.25f; d[at[i]] = x * 0.22f + low[i] * 0.86f; at[i] = (at[i] + 1) % d.size; s += o }
                    for (i in 4..5) { val d = delays[i]; val o = d[at[i]]; val v = s + o * 0.5f; d[at[i]] = v; at[i] = (at[i] + 1) % d.size; s = o - v * 0.5f }
                    y = x * 0.8f + s * 0.55f
                }
                3 -> y *= 0.72f
                5 -> y = tanh(y * 2.6f) * 0.7f
                8 -> y = (x * 0.35f + x * sin(2 * PI * 55 * n / rate).toFloat() * 1.1f)
                9 -> y *= (1.25f + 0.2f * sin(2 * PI * 0.7 * n / rate).toFloat())
                10 -> { val p = sin(2 * PI * 0.12 * n / rate).toFloat() * 0.92f; y = x * sqrt((1f + (if (side == 0) -p else p)) / 2f) * 1.35f }
            }
            return y
        }
    }

    /** Standard second-order filter (RBJ cookbook). */
    private class Eq(private val b0: Double, private val b1: Double, private val b2: Double, private val a1: Double, private val a2: Double) {
        private var z1 = 0.0
        private var z2 = 0.0
        fun run(x: Float): Float { val y = b0 * x + z1; z1 = b1 * x - a1 * y + z2; z2 = b2 * x - a2 * y; return y.toFloat() }

        companion object {
            fun pass(rate: Int, hz: Float, high: Boolean): Eq {
                val w = 2 * PI * min(hz.toDouble(), rate * 0.45) / rate; val al = sin(w) / (2 * 0.707); val c = cos(w); val a0 = 1 + al
                val k = if (high) (1 + c) / 2 else (1 - c) / 2
                return Eq(k / a0, (if (high) -2 * k else 2 * k) / a0, k / a0, -2 * c / a0, (1 - al) / a0)
            }
            fun peak(rate: Int, hz: Float, db: Float): Eq {
                val a = Math.pow(10.0, db / 40.0); val w = 2 * PI * hz / rate; val al = sin(w) / 2; val c = cos(w); val a0 = 1 + al / a
                return Eq((1 + al * a) / a0, -2 * c / a0, (1 - al * a) / a0, -2 * c / a0, (1 - al / a) / a0)
            }
            fun shelf(rate: Int, hz: Float, db: Float): Eq {
                val a = Math.pow(10.0, db / 40.0); val w = 2 * PI * hz / rate; val c = cos(w); val q = 2 * sqrt(a) * (sin(w) / 2 * sqrt(2.0)); val a0 = (a + 1) + (a - 1) * c + q
                return Eq(a * ((a + 1) - (a - 1) * c + q) / a0, 2 * a * ((a - 1) - (a + 1) * c) / a0, a * ((a + 1) - (a - 1) * c - q) / a0, -2 * ((a - 1) + (a + 1) * c) / a0, ((a + 1) + (a - 1) * c - q) / a0)
            }
        }
    }

    companion object {
        /** Deep voice and chipmunk change the pitch; the length stays the same. */
        fun pitch(fx: Int): AudioProcessor? = when (fx) { 6 -> 0.74f; 7 -> 1.55f; else -> null }?.let { p -> SonicAudioProcessor().apply { setPitch(p) } }
    }
}
