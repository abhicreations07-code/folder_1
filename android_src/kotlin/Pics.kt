package com.abhicreations.procut

import android.content.ContentValues
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Canvas
import android.graphics.ImageDecoder
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.OpenableColumns
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

/** Makes photos smaller without a visible difference. */
object Pics {
    fun bytes(ctx: Context, u: Uri): Long {
        if (u.scheme == "file") return File(u.path!!).length()
        ctx.contentResolver.query(u, arrayOf(OpenableColumns.SIZE), null, null, null)?.use { if (it.moveToFirst() && !it.isNull(0)) return it.getLong(0) }
        return ctx.contentResolver.openInputStream(u)?.use { s -> var n = 0L; val b = ByteArray(65536); while (true) { val k = s.read(b); if (k < 0) break; n += k }; n } ?: 0
    }

    /**
     * want: the largest size in bytes, or 0 for "as small as it goes while it still looks the same".
     * w, h: the new width and height, or 0 to keep them. kind: jpg, webp or png.
     */
    fun shrink(ctx: Context, uri: String, w: Int, h: Int, want: Long, kind: String): Map<String, Any?> {
        val u = Uri.parse(uri)
        val src = if (u.scheme == "file") ImageDecoder.createSource(File(u.path!!)) else ImageDecoder.createSource(ctx.contentResolver, u)
        var b = ImageDecoder.decodeBitmap(src) { d, i, _ ->
            d.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            d.setTargetColorSpace(android.graphics.ColorSpace.get(android.graphics.ColorSpace.Named.SRGB))
            if (w > 0 && h > 0) d.setTargetSize(w, h) else if (i.size.width.toLong() * i.size.height > 60_000_000) { val k = sqrt(60e6 / (i.size.width.toDouble() * i.size.height)); d.setTargetSize((i.size.width * k).toInt(), (i.size.height * k).toInt()) }
        }
        val before = bytes(ctx, u)
        if (kind == "jpg" && b.hasAlpha()) { val n = Bitmap.createBitmap(b.width, b.height, Bitmap.Config.ARGB_8888); Canvas(n).apply { drawColor(Color.WHITE); drawBitmap(b, 0f, 0f, null) }; b = n }
        val f = when (kind) { "png" -> Bitmap.CompressFormat.PNG; "webp" -> if (Build.VERSION.SDK_INT >= 30) Bitmap.CompressFormat.WEBP_LOSSY else @Suppress("DEPRECATION") Bitmap.CompressFormat.WEBP; else -> Bitmap.CompressFormat.JPEG }
        fun pack(q: Int, x: Bitmap = b) = ByteArrayOutputStream().also { x.compress(f, q, it) }.toByteArray()
        var best: ByteArray
        var like = 1.0
        val eye = Eye(b)
        if (kind == "png") best = pack(100)
        else if (want <= 0) {
            // the smallest quality number whose picture still looks the same
            var lo = 40; var hi = 96
            best = pack(hi)
            while (lo <= hi) { val q = (lo + hi) / 2; val p = pack(q); if (eye.same(p) >= GOOD) { best = p; hi = q - 1 } else lo = q + 1 }
            like = eye.same(best)
        } else {
            var lo = 5; var hi = 97
            var got: ByteArray? = null
            while (lo <= hi) { val q = (lo + hi) / 2; val p = pack(q); if (p.size <= want) { got = p; lo = q + 1 } else hi = q - 1 }
            // when even poor quality is too big, a slightly smaller picture looks better than a broken one
            var k = 0.85
            while (got == null || (eye.same(got) < 0.93 && k > 0.2 && w == 0)) {
                val x = Bitmap.createScaledBitmap(b, max(16, (b.width * k).roundToInt()), max(16, (b.height * k).roundToInt()), true)
                lo = 30; hi = 95
                var g: ByteArray? = null
                while (lo <= hi) { val q = (lo + hi) / 2; val p = pack(q, x); if (p.size <= want) { g = p; lo = q + 1 } else hi = q - 1 }
                if (g != null && (got == null || eye.same(g) > eye.same(got))) got = g
                k *= 0.8
                if (k < 0.05) break
            }
            best = got ?: pack(5)
            like = eye.same(best)
        }
        val o = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(best, 0, best.size, o)
        val t = if (u.scheme == "file") u.path!!.substringAfterLast('.').lowercase() else ctx.contentResolver.getType(u) ?: ""
        val from = when { t.endsWith("jpeg") || t.endsWith("jpg") -> "jpg"; t.endsWith("png") -> "png"; t.endsWith("webp") -> "webp"; else -> null }
        // Already as small as it can be: the original is given back, never a bigger file.
        val keep = want <= 0 && w == 0 && best.size >= before && before > 0 && from != null
        val out = File(File(ctx.cacheDir, "pics").apply { mkdirs() }, "p${System.nanoTime()}.${if (keep) from else kind}")
        if (keep) out.outputStream().use { x -> (if (u.scheme == "file") File(u.path!!).inputStream() else ctx.contentResolver.openInputStream(u)!!).use { it.copyTo(x) } } else out.writeBytes(best)
        return mapOf("path" to out.path, "uri" to Uri.fromFile(out).toString(), "before" to before, "bytes" to out.length(), "w" to o.outWidth, "h" to o.outHeight, "like" to if (keep) 1.0 else like)
    }

    private const val GOOD = 0.965

    /** Compares pictures the way structural similarity (SSIM) does, at full detail on many small squares. */
    private class Eye(private val b: Bitmap) {
        private val spots: List<Triple<Int, Int, Int>>
        private val was: List<FloatArray>
        init {
            val s = min(96, min(b.width, b.height))
            val nx = min(6, b.width / s).coerceAtLeast(1); val ny = min(6, b.height / s).coerceAtLeast(1)
            spots = (0 until nx * ny).map { i -> val x = if (nx == 1) 0 else (b.width - s) * (i % nx) / (nx - 1); val y = if (ny == 1) 0 else (b.height - s) * (i / nx) / (ny - 1); Triple(x, y, s) }
            was = spots.map { grey(b, it) }
        }
        private fun grey(x: Bitmap, p: Triple<Int, Int, Int>): FloatArray {
            val a = IntArray(p.third * p.third); x.getPixels(a, 0, p.third, p.first, p.second, p.third, p.third)
            return FloatArray(a.size) { val c = a[it]; 0.299f * (c shr 16 and 255) + 0.587f * (c shr 8 and 255) + 0.114f * (c and 255) }
        }
        fun same(p: ByteArray): Double {
            var d = BitmapFactory.decodeByteArray(p, 0, p.size) ?: return 0.0
            if (d.width != b.width || d.height != b.height) d = Bitmap.createScaledBitmap(d, b.width, b.height, true)
            val l = spots.mapIndexed { i, s -> ssim(was[i], grey(d, s), s.third) }.sorted()
            d.recycle()
            return l.average() * 0.6 + l.take(max(1, l.size / 5)).average() * 0.4       // the weakest places count more
        }
        private fun ssim(a: FloatArray, b: FloatArray, w: Int): Double {
            var sum = 0.0; var n = 0
            var y = 0
            while (y + 8 <= w) { var x = 0
                while (x + 8 <= w) {
                    var ma = 0f; var mb = 0f; var aa = 0f; var bb = 0f; var ab = 0f
                    for (j in 0..7) for (i in 0..7) { val p = a[(y + j) * w + x + i]; val q = b[(y + j) * w + x + i]; ma += p; mb += q; aa += p * p; bb += q * q; ab += p * q }
                    ma /= 64; mb /= 64; val va = aa / 64 - ma * ma; val vb = bb / 64 - mb * mb; val c = ab / 64 - ma * mb
                    sum += ((2 * ma * mb + 6.5025) * (2 * c + 58.5225)) / ((ma * ma + mb * mb + 6.5025) * (va + vb + 58.5225)); n++
                    x += 4 }
                y += 4 }
            return sum / max(1, n)
        }
    }

    fun toGallery(ctx: Context, path: String, name: String): Uri {
        val f = File(path)
        val v = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, "$name.${f.extension}")
            put(MediaStore.Images.Media.MIME_TYPE, when (f.extension) { "png" -> "image/png"; "webp" -> "image/webp"; else -> "image/jpeg" })
            put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/ProCut")
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val r = ctx.contentResolver
        val u = r.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, v) ?: throw IllegalStateException("Gallery did not accept the photo")
        r.openOutputStream(u)!!.use { o -> f.inputStream().use { it.copyTo(o) } }
        r.update(u, ContentValues().apply { put(MediaStore.Images.Media.IS_PENDING, 0) }, null, null)
        return u
    }
}
