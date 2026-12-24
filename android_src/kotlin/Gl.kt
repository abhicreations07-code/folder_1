@file:androidx.annotation.OptIn(androidx.media3.common.util.UnstableApi::class)

package com.abhicreations.procut

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.opengl.GLES20
import android.opengl.GLUtils
import android.opengl.Matrix
import androidx.media3.common.VideoFrameProcessingException
import androidx.media3.common.util.Size
import androidx.media3.effect.BaseGlShaderProgram
import androidx.media3.effect.GlEffect
import androidx.media3.effect.GlShaderProgram
import org.json.JSONArray
import org.json.JSONObject
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import kotlin.math.PI
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin

/** Reads the shader files that Flutter packs into the app. */
object Shaders {
    private val cache = HashMap<String, String>()
    @Synchronized
    fun get(ctx: Context, name: String): String = cache.getOrPut(name) {
        ctx.assets.open("flutter_assets/assets/shaders/$name").bufferedReader().use { it.readText() }
    }
}

private val ZERO = FloatArray(53)

/** The colour tables of the cinema looks: pictures of 1024 x 32 points. */
object Luts {
    private val all = HashMap<String, Bitmap?>()
    @Synchronized
    fun get(ctx: Context, id: String): Bitmap? = all.getOrPut(id) {
        runCatching { ctx.assets.open("flutter_assets/assets/lut/$id.png").use { BitmapFactory.decodeStream(it, null, BitmapFactory.Options().apply { inScaled = false; inPreferredConfig = Bitmap.Config.ARGB_8888 }) } }.getOrNull()
    }
}

/** A very small GL program: uniforms the driver removed are ignored. */
class Prog(vert: String, frag: String) {
    private val id: Int
    private val loc = HashMap<String, Int>()

    init {
        val v = compile(GLES20.GL_VERTEX_SHADER, vert)
        val f = compile(GLES20.GL_FRAGMENT_SHADER, frag)
        id = GLES20.glCreateProgram()
        GLES20.glAttachShader(id, v)
        GLES20.glAttachShader(id, f)
        GLES20.glBindAttribLocation(id, 0, "aPos")
        GLES20.glLinkProgram(id)
        val ok = IntArray(1)
        GLES20.glGetProgramiv(id, GLES20.GL_LINK_STATUS, ok, 0)
        if (ok[0] == 0) throw VideoFrameProcessingException("link: " + GLES20.glGetProgramInfoLog(id))
        GLES20.glDeleteShader(v)
        GLES20.glDeleteShader(f)
    }

    private fun compile(type: Int, src: String): Int {
        val s = GLES20.glCreateShader(type)
        GLES20.glShaderSource(s, src)
        GLES20.glCompileShader(s)
        val ok = IntArray(1)
        GLES20.glGetShaderiv(s, GLES20.GL_COMPILE_STATUS, ok, 0)
        if (ok[0] == 0) throw VideoFrameProcessingException("compile: " + GLES20.glGetShaderInfoLog(s))
        return s
    }

    private fun l(n: String) = loc.getOrPut(n) { GLES20.glGetUniformLocation(id, n) }
    fun use() = GLES20.glUseProgram(id)
    fun f(n: String, v: Float) = GLES20.glUniform1f(l(n), v)
    fun f2(n: String, a: Float, b: Float) = GLES20.glUniform2f(l(n), a, b)
    fun f3(n: String, v: FloatArray) = GLES20.glUniform3f(l(n), v[0], v[1], v[2])
    fun fv(n: String, v: FloatArray) = GLES20.glUniform1fv(l(n), v.size, v, 0)
    fun m4(n: String, v: FloatArray) = GLES20.glUniformMatrix4fv(l(n), 1, false, v, 0)
    fun tex(n: String, t: Int, unit: Int) {
        GLES20.glActiveTexture(GLES20.GL_TEXTURE0 + unit)
        GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, t)
        GLES20.glUniform1i(l(n), unit)
    }
    fun draw() {
        GLES20.glBindBuffer(GLES20.GL_ARRAY_BUFFER, 0)
        GLES20.glEnableVertexAttribArray(0)
        quad.position(0)
        GLES20.glVertexAttribPointer(0, 4, GLES20.GL_FLOAT, false, 0, quad)
        GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4)
        GLES20.glActiveTexture(GLES20.GL_TEXTURE0)
    }
    fun release() = GLES20.glDeleteProgram(id)

    companion object {
        private val quad: FloatBuffer = ByteBuffer.allocateDirect(64).order(ByteOrder.nativeOrder()).asFloatBuffer().apply {
            put(floatArrayOf(-1f, -1f, 0f, 1f, 1f, -1f, 0f, 1f, -1f, 1f, 0f, 1f, 1f, 1f, 0f, 1f)); position(0)
        }
    }
}

/**
 * Compiled programs are kept while one project version is shown, so the picture does not wait at every cut.
 * They belong to the GL context they were made in and are deleted there.
 */
object ProgPool {
    private class Entry(val prog: Prog) { var refs = 0 }
    private data class Place(val gen: Int, val gl: android.opengl.EGLContext)
    private val all = HashMap<Place, HashMap<String, Entry>>()
    @Volatile var gen = 0
        private set

    @Synchronized fun next() { gen++; all.keys.removeAll { it.gen < gen - 6 } }

    @Synchronized fun get(gen: Int, src: String, make: () -> Prog): Prog {
        val e = all.getOrPut(Place(gen, android.opengl.EGL14.eglGetCurrentContext())) { HashMap() }.getOrPut(src) { Entry(make()) }
        e.refs++
        return e.prog
    }

    @Synchronized fun done(gen: Int, used: Collection<String>) {
        val place = Place(gen, android.opengl.EGL14.eglGetCurrentContext())
        val m = all[place] ?: return
        for (u in used) m[u]?.let { it.refs-- }
        if (gen == this.gen) return
        m.values.filter { it.refs <= 0 }.forEach { it.prog.release() }
        m.values.removeAll { it.refs <= 0 }
        if (m.isEmpty()) all.remove(place)
    }
}

/** A texture we can draw into. */
class Target(val w: Int, val h: Int) {
    val tex: Int
    private val fbo: Int

    init {
        val t = IntArray(1)
        GLES20.glGenTextures(1, t, 0)
        tex = t[0]
        texParams(tex)
        GLES20.glTexImage2D(GLES20.GL_TEXTURE_2D, 0, GLES20.GL_RGBA, w, h, 0, GLES20.GL_RGBA, GLES20.GL_UNSIGNED_BYTE, null)
        GLES20.glGenFramebuffers(1, t, 0)
        fbo = t[0]
        val old = IntArray(1)
        GLES20.glGetIntegerv(GLES20.GL_FRAMEBUFFER_BINDING, old, 0)
        GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, fbo)
        GLES20.glFramebufferTexture2D(GLES20.GL_FRAMEBUFFER, GLES20.GL_COLOR_ATTACHMENT0, GLES20.GL_TEXTURE_2D, tex, 0)
        GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, old[0])
    }

    fun bind() {
        GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, fbo)
        GLES20.glViewport(0, 0, w, h)
    }

    fun release() {
        GLES20.glDeleteFramebuffers(1, intArrayOf(fbo), 0)
        GLES20.glDeleteTextures(1, intArrayOf(tex), 0)
    }
}

fun texParams(t: Int) {
    GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, t)
    GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_LINEAR)
    GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_MAG_FILTER, GLES20.GL_LINEAR)
    GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_CLAMP_TO_EDGE)
    GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_WRAP_T, GLES20.GL_CLAMP_TO_EDGE)
}

fun upload(bmp: Bitmap, old: Int): Int {
    var t = old
    if (t == 0) { val a = IntArray(1); GLES20.glGenTextures(1, a, 0); t = a[0] }
    texParams(t)
    val b = if (bmp.config == Bitmap.Config.ARGB_8888) bmp else bmp.copy(Bitmap.Config.ARGB_8888, false)
    GLUtils.texImage2D(GLES20.GL_TEXTURE_2D, 0, b, 0)
    return t
}

fun JSONArray.floats(): FloatArray = FloatArray(length()) { getDouble(it).toFloat() }

/** Everything about how one clip looks. Swapped live while a slider moves. */
class Look(j: JSONObject, val startUs: Long, val durUs: Long) {
    /** A video that lies on top of the main one: its place is set when the layers are joined, not in the clip shader. */
    val layer = j.optBoolean("layer")
    val fill = layer || j.optString("fit") == "fill"
    val alpha = j.optDouble("alpha", 1.0).toFloat()
    val zoom = j.optDouble("zoom", 1.0).toFloat()
    val ox = j.optDouble("ox", 0.0).toFloat()
    val oy = j.optDouble("oy", 0.0).toFloat()
    val rot90 = j.optInt("rot90", 0)
    val ang = j.optDouble("ang", 0.0).toFloat()
    val mx = if (j.optBoolean("mx")) -1f else 1f
    val my = if (j.optBoolean("my")) -1f else 1f
    val bg = if (layer) 0 else j.optInt("bg", 0)
    val bgCol = j.optJSONArray("bgCol")?.floats() ?: floatArrayOf(0f, 0f, 0f)
    val adj = j.optJSONArray("adj")?.floats()?.copyOf(53) ?: FloatArray(53)
    val key = if (j.optBoolean("key")) (j.optJSONArray("keyCol")?.floats() ?: floatArrayOf(0f, 0.8f, 0.2f)) else null   // green screen
    val keySet = j.optJSONArray("keySet")?.floats()?.copyOf(3) ?: floatArrayOf(0.6f, 0.35f, 0.9f)
    val hsl = (18 until 42).any { adj[it] != 0f }   // single colours are changed
    val flt = j.optJSONArray("flt")?.floats()?.copyOf(16) ?: FloatArray(16)
    val fi = j.optDouble("fi", 0.0).toFloat()
    /** A table of colours from assets/lut, or nothing. */
    val lut = j.optString("lut", "")
    val fx = j.optInt("fx", 0)
    val fxi = j.optDouble("fxi", 0.7).toFloat()
    val animIn = j.optInt("ain", 0)
    val animInS = j.optDouble("aind", 0.5).toFloat()
    val animOut = j.optInt("aout", 0)
    val animOutS = j.optDouble("aoutd", 0.5).toFloat()
    val tr: String? = j.optString("tr", "").ifEmpty { null }
    /** Slow movement for the whole length, as in films: 1 closer, 2 away, 3 to the left, 4 to the right, 5 up, 6 with a slight turn. */
    val move = j.optInt("move", 0)
    val trUs = j.optLong("trMs", 0) * 1000L

    class Pose(var a: Float = 1f, var s: Float = 1f, var x: Float = 0f, var y: Float = 0f, var r: Float = 0f)

    fun pose(t: Float, still: Boolean = false): Pose {
        val p = Pose()
        val d = durUs / 1e6f
        if (move > 0) {
            val k = (t / d).coerceIn(0f, 1f)
            val c = k - 0.5f
            when (move) {
                1 -> p.s *= 1.02f + 0.16f * k
                2 -> p.s *= 1.18f - 0.16f * k
                3 -> { p.s *= 1.16f; p.x -= 0.13f * c }
                4 -> { p.s *= 1.16f; p.x += 0.13f * c }
                5 -> { p.s *= 1.16f; p.y -= 0.13f * c }
                6 -> { p.s *= 1.10f + 0.12f * k; p.r += 0.05f * c }
            }
        }
        if (animIn > 0 && t < animInS) apply(p, animIn, (t / animInS).coerceIn(0f, 1f))
        if (still) return p   // the last picture in a transition: no leaving animation on top of it
        if (animOut > 0 && t > d - animOutS) apply(p, animOut, ((d - t) / animOutS).coerceIn(0f, 1f))
        return p
    }

    private fun apply(p: Pose, id: Int, k: Float) {
        val e = 1f - (1f - k).pow(3)       // ease out
        val q = 1f - e
        when (id) {
            1 -> p.a *= k
            2 -> { p.s *= 1f + 0.6f * q; p.a *= min(1f, k * 2f) }
            3 -> { p.s *= max(0.05f, e); p.a *= min(1f, k * 2f) }
            4 -> p.x -= q
            5 -> p.x += q
            6 -> p.y -= q
            7 -> p.y += q
            8 -> { p.r += q * 1.6f; p.s *= 1f + 0.8f * q; p.a *= min(1f, k * 2f) }
            9 -> p.s *= if (k >= 1f) 1f else 1f + 0.18f * sin(k * 3f * PI.toFloat()) * (1f - k) - 0.35f * q
        }
    }
}

class Holder(@Volatile var look: Look)

/** Frames of the clip before this one, used while the transition runs. */
class Tail(val frames: () -> List<Bitmap>, val look: () -> Look, val endS: Float)

class ClipFx(private val holder: Holder, private val outW: Int, private val outH: Int, private val tail: Tail?) : GlEffect {
    private val gen = ProgPool.gen
    override fun toGlShaderProgram(context: Context, useHdr: Boolean): GlShaderProgram = ClipProgram(context, holder, outW, outH, tail, gen)
}

private class ClipProgram(private val ctx: Context, private val holder: Holder, private val W: Int, private val H: Int, private val tail: Tail?, private val gen: Int) :
    BaseGlShaderProgram(false, 1) {
    private var sw = 1
    private var sh = 1
    private val used = HashMap<String, Prog>()

    private fun prog(name: String, head: String = "", tail: String = ""): Prog = used.getOrPut(head + name) {
        ProgPool.get(gen, head + name) {
            Prog(Shaders.get(ctx, "vert.glsl"), head + (if (tail.isEmpty()) "" else Shaders.get(ctx, "tr_head.glsl")) + Shaders.get(ctx, name) + (if (tail.isEmpty()) "" else Shaders.get(ctx, tail)))
        }
    }

    private var bgA: Target? = null
    private var full: Target? = null
    private var full2: Target? = null
    private var tailTex = 0
    private var glow: Target? = null
    private val lutTex = HashMap<String, Int>()
    private var tailIdx = -1

    override fun configure(inputWidth: Int, inputHeight: Int): Size {
        sw = inputWidth; sh = inputHeight
        return Size(W, H)
    }

    override fun drawFrame(inputTexId: Int, presentationTimeUs: Long) {
        val fb = IntArray(1)
        val vp = IntArray(4)
        GLES20.glGetIntegerv(GLES20.GL_FRAMEBUFFER_BINDING, fb, 0)
        GLES20.glGetIntegerv(GLES20.GL_VIEWPORT, vp, 0)
        GLES20.glDisable(GLES20.GL_BLEND)
        val back = { GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, fb[0]); GLES20.glViewport(vp[0], vp[1], vp[2], vp[3]) }
        val look = holder.look
        val t = (presentationTimeUs - look.startUs) / 1e6f
        val trS = look.trUs / 1e6f
        val inTrans = look.tr != null && tail != null && t < trS && trS > 0.02f
        if (!inTrans) {
            clipPass(look, inputTexId, sw, sh, false, t, back)
        } else {
            val a = full ?: Target(W, H).also { full = it }
            val b = full2 ?: Target(W, H).also { full2 = it }
            clipPass(look, inputTexId, sw, sh, false, t, { b.bind() })
            val frames = tail!!.frames()
            if (frames.isNotEmpty()) {
                val i = min(frames.size - 1, (max(0f, t) / trS * frames.size).toInt())
                if (i != tailIdx) { tailTex = upload(frames[i], tailTex); tailIdx = i }
                val f = frames[i]
                clipPass(tail.look(), tailTex, f.width, f.height, true, tail.endS, { a.bind() }, still = true)
            } else { a.bind(); GLES20.glClearColor(0f, 0f, 0f, 1f); GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT) }
            val trans = prog("tr/${look.tr}.glsl", tail = "tr_tail.glsl")
            back()
            trans.apply {
                use(); tex("uFrom", a.tex, 0); tex("uTo", b.tex, 1)
                f("progress", (t / trS).coerceIn(0f, 1f).let { it * 0.45f + it * it * (3f - 2f * it) * 0.55f })   // eased, so it starts and stops softly
                f("ratio", W.toFloat() / H); draw()
            }
        }
        val e = GLES20.glGetError()
        if (e != 0) throw VideoFrameProcessingException("GL error $e in clip pass", presentationTimeUs)
    }

    private fun clipPass(l: Look, tex: Int, w: Int, h: Int, flip: Boolean, t: Float, dst: () -> Unit, still: Boolean = false) {
        val turned = l.rot90 % 2 != 0
        val rw = if (turned) h else w
        val rh = if (turned) w else h
        val kx = W.toFloat() / rw
        val ky = H.toFloat() / rh
        val p = if (l.layer) Look.Pose() else l.pose(if (still) l.durUs / 1e6f else t, still)
        val zoom = if (l.layer) 1f else l.zoom
        val ox = if (l.layer) 0f else l.ox
        val oy = if (l.layer) 0f else l.oy
        val ang = (l.rot90 * PI / 2 + (if (l.layer) 0f else l.ang) * PI / 180).toFloat() + p.r
        if (l.bg == 1) {
            val s = 48
            val b = bgA ?: Target(max(8, if (W > H) s * W / H else s), max(8, if (H > W) s * H / W else s)).also { bgA = it }
            b.bind()
            prog("bg.glsl").apply {
                use(); tex("uTex", tex, 0); f2("uOut", W.toFloat(), H.toFloat()); f2("uSrc", w.toFloat(), h.toFloat())
                f("uFlipY", if (flip) 1f else 0f); f("uAng", (l.rot90 * PI / 2).toFloat()); f2("uMir", l.mx, l.my); f("uRot", if (turned) 1f else 0f); draw()
            }
        }
        val table = if (l.lut.isEmpty() || l.fi <= 0.001f) 0 else lutTex.getOrPut(l.lut) { Luts.get(ctx, l.lut)?.let { upload(it, 0) } ?: 0 }
        fun paint(plain: Boolean, small: Int) {
            val t3 = if (plain) 0 else table
            prog("clip.glsl", "#define FX ${if (plain) 0 else l.fx}\n#define LUT ${if (t3 != 0) 1 else 0}\n#define HSL ${if (l.hsl && !plain) 1 else 0}\n#define KEY ${if (l.key != null) 1 else 0}\n#define LAYER ${if (l.layer) 1 else 0}\n").apply {
                use()
                tex("uTex", tex, 0)
                tex("uBg", bgA?.tex ?: tex, 1)
                if (t3 != 0) { tex("uLut", t3, 2); tex("uSmall", small, 3) }
                f2("uOut", W.toFloat(), H.toFloat()); f2("uSrc", w.toFloat(), h.toFloat())
                f("uFlipY", if (flip) 1f else 0f)
                f("uPx", (if (l.fill) max(kx, ky) else min(kx, ky)) * zoom * p.s)
                f("uAng", ang); f2("uOff", ox + p.x, -(oy + p.y)); f2("uMir", l.mx, l.my)
                f("uBgMode", l.bg.toFloat()); f3("uBgCol", l.bgCol); f("uAlpha", if (plain) 1f else p.a)
                fv("uA", if (plain) ZERO else l.adj); fv("uF", l.flt); f("uFi", if (plain) 0f else l.fi)
                l.key?.let { f3("uKeyCol", it); f3("uKey", l.keySet) }
                f("uFxI", l.fxi); f("uT", max(0f, t))
                draw()
            }
        }
        var small = tex
        if (table != 0 && l.fx == 0 && l.flt[1] > 0.001f) {
            val s = glow ?: Target(max(8, W / 8), max(8, H / 8)).also { glow = it }
            s.bind(); paint(true, 0); small = s.tex
        }
        dst()
        paint(false, small)
    }

    override fun release() {
        super.release()
        ProgPool.done(gen, used.keys); used.clear()
        bgA?.release(); full?.release(); full2?.release(); glow?.release()
        if (tailTex != 0) GLES20.glDeleteTextures(1, intArrayOf(tailTex), 0)
        for (t in lutTex.values) if (t != 0) GLES20.glDeleteTextures(1, intArrayOf(t), 0)
        lutTex.clear()
    }
}

/** Text, stickers and photos drawn on top when the video is exported. */
class Over(j: JSONObject) {
    val png: String = j.getString("png")
    val startUs = j.getLong("startMs") * 1000
    val endUs = j.getLong("endMs") * 1000
    val x = j.getDouble("x").toFloat()
    val y = j.getDouble("y").toFloat()
    val w = j.getDouble("w").toFloat()
    val h = j.getDouble("h").toFloat()
    val rot = j.getDouble("rot").toFloat()
    val fps = j.getInt("fps")
    val anim = j.getJSONArray("anim").floats()   // 9 numbers for each step: see pieceAt in overs.dart
    val add = j.optBoolean("add")
    val bx = j.optDouble("bx", 0.0).toFloat()
    val by = j.optDouble("by", 0.0).toFloat()
    val band = j.optDouble("sw", 0.1).toFloat()
}

class OverFx(private val list: List<Over>) : GlEffect {
    override fun toGlShaderProgram(context: Context, useHdr: Boolean): GlShaderProgram = OverProgram(context, list)
}

private class OverProgram(private val ctx: Context, private val list: List<Over>) : BaseGlShaderProgram(false, 1) {
    private var w = 1
    private var h = 1
    private val texs = IntArray(list.size)
    private var copy: Prog? = null
    private var over: Prog? = null

    override fun configure(inputWidth: Int, inputHeight: Int): Size { w = inputWidth; h = inputHeight; return Size(w, h) }

    override fun drawFrame(inputTexId: Int, presentationTimeUs: Long) {
        GLES20.glDisable(GLES20.GL_BLEND)
        (copy ?: Prog(Shaders.get(ctx, "vert.glsl"), Shaders.get(ctx, "copy.glsl")).also { copy = it }).apply { use(); tex("uTex", inputTexId, 0); draw() }
        val p = over ?: Prog(Shaders.get(ctx, "ov_vert.glsl"), Shaders.get(ctx, "ov_frag.glsl")).also { over = it }
        for ((i, o) in list.withIndex()) {
            if (presentationTimeUs < o.startUs || presentationTimeUs >= o.endUs) {
                if (texs[i] != 0) { GLES20.glDeleteTextures(1, intArrayOf(texs[i]), 0); texs[i] = 0 }
                continue
            }
            if (texs[i] == 0) texs[i] = upload(BitmapFactory.decodeFile(o.png) ?: continue, 0)
            val n = o.anim.size / 9
            val k = ((presentationTimeUs - o.startUs) * o.fps / 1_000_000L).toInt().coerceIn(0, n - 1) * 9
            if (o.anim[k] < 0.004f || o.anim[k + 1] <= 0f) continue
            val m = FloatArray(16)
            Matrix.setIdentityM(m, 0)
            Matrix.scaleM(m, 0, 2f / w, 2f / h, 1f)
            Matrix.translateM(m, 0, (o.x + o.anim[k + 2] - 0.5f) * w, (0.5f - o.y - o.anim[k + 3]) * h, 0f)
            Matrix.rotateM(m, 0, -Math.toDegrees((o.rot + o.anim[k + 4]).toDouble()).toFloat(), 0f, 0f, 1f)
            val s = o.anim[k + 1]
            Matrix.scaleM(m, 0, o.w * w * s / 2f, o.h * h * s / 2f, 1f)
            GLES20.glEnable(GLES20.GL_BLEND)
            GLES20.glBlendFunc(GLES20.GL_ONE, if (o.add) GLES20.GL_ONE else GLES20.GL_ONE_MINUS_SRC_ALPHA)
            p.use(); p.m4("uM", m); p.f("uAlpha", o.anim[k])
            p.f2("uShow", o.anim[k + 5], o.anim[k + 6]); p.f2("uBlur", o.anim[k + 7] * o.bx, o.anim[k + 7] * o.by); p.f("uShine", o.anim[k + 8]); p.f("uBand", o.band)
            p.tex("uTex", texs[i], 0); p.draw()
        }
        GLES20.glDisable(GLES20.GL_BLEND)
    }

    override fun release() {
        super.release()
        copy?.release(); over?.release()
        GLES20.glDeleteTextures(texs.size, texs, 0)
    }
}
