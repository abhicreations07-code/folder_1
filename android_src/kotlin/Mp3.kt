package com.abhicreations.procut

/** Writes MP3 with LAME. */
object Mp3 {
    init { System.loadLibrary("procutmp3") }
    external fun open(rate: Int, kbps: Int): Long
    external fun put(h: Long, pcm: ShortArray, frames: Int, out: ByteArray): Int
    external fun end(h: Long, out: ByteArray): Int
}
