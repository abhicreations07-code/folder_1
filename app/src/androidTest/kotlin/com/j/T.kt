package com.j
import android.util.Log
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Test
import java.io.File
class T { @Test fun go() {
  val i = InstrumentationRegistry.getInstrumentation(); val d = i.targetContext.filesDir
  val p = File(d,"a.pdf"); i.context.assets.open("bill.pdf").use { a -> p.outputStream().use { a.copyTo(it) } }
  val o = File(d,"o.jpg"); val t=System.currentTimeMillis(); BillJpg.make(p,o,7680)
  Log.i("JPGT","ms ${System.currentTimeMillis()-t} bytes ${o.length()}"); Thread.sleep(45000)
} }
