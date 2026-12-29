package com.j


import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Rect
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import java.io.File
import kotlin.math.min
import kotlin.math.roundToInt

/** The first page of a bill as a very large photo. The letters are drawn at that size, so they stay sharp when zoomed. */
object BillJpg {
    private const val SIDE = 0f // points cut from the white left and right sides
    private const val GAP = 22f // points that stay of the widest empty band

    fun make(pdf: File, out: File, long: Int) {
        ParcelFileDescriptor.open(pdf, ParcelFileDescriptor.MODE_READ_ONLY).use { fd ->
            PdfRenderer(fd).use { doc ->
                doc.openPage(0).use { page ->
                    val pw = page.width.toFloat()
                    val ph = page.height.toFloat()
                    val (from, len) = band(page)
                    val cut = if (len > GAP) len - GAP else 0f
                    val s = min(long / (ph - cut), long * .75f / (pw - 2 * SIDE))
                    val w = ((pw - 2 * SIDE) * s).roundToInt()
                    val h = ((ph - cut) * s).roundToInt()
                    val b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
                    try {
                        b.eraseColor(Color.WHITE)
                        val split = if (cut > 0) ((from + GAP / 2) * s).roundToInt() else h
                        draw(page, b, Rect(0, 0, w, split), s, 0f)
                        if (split < h) draw(page, b, Rect(0, split, w, h), s, cut * s)
                        out.parentFile?.mkdirs()
                        out.outputStream().buffered().use { check(b.compress(Bitmap.CompressFormat.JPEG, 93, it)) }
                    } finally {
                        b.recycle()
                    }
                }
            }
        }
    }

    private fun draw(page: PdfRenderer.Page, b: Bitmap, part: Rect, s: Float, up: Float) {
        val m = Matrix()
        m.setScale(s, s)
        m.postTranslate(-SIDE * s, -up)
        page.render(b, part, m, PdfRenderer.Page.RENDER_MODE_FOR_PRINT)
    }

    /** Where the widest empty band of the page begins and how high it is, in points. */
    private fun band(page: PdfRenderer.Page): Pair<Float, Float> {
        val z = 2
        val w = page.width * z
        val h = page.height * z
        val b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        try {
            b.eraseColor(Color.WHITE)
            page.render(b, null, null, PdfRenderer.Page.RENDER_MODE_FOR_PRINT)
            val row = IntArray(w)
            var from = 0
            var len = 0
            var start = 0
            for (y in 0..h) {
                if (y < h) {
                    b.getPixels(row, 0, w, 0, y, w, 1)
                    if (row.all { Color.red(it) >= 245 && Color.green(it) >= 245 && Color.blue(it) >= 245 }) continue
                }
                if (y - start > len) {
                    from = start
                    len = y - start
                }
                start = y + 1
            }
            return Pair(from.toFloat() / z, len.toFloat() / z)
        } finally {
            b.recycle()
        }
    }
}
