"""Adds the native side of "Send on WhatsApp" for bill files (see lib/billfile.dart)."""
import glob, os, re

A = 'android/app/src/main/'
main = glob.glob(A + 'kotlin/**/MainActivity.kt', recursive=True)[0]
pkg = re.search(r'^package\s+([\w.]+)', open(main).read(), re.M).group(1)

open(main, 'w').write('package ' + pkg + '''

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.pm.PackageManager
import android.net.Uri
import android.content.ClipData
import android.content.Intent
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.speech.RecognizerIntent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class BillFiles : FileProvider()

class MainActivity : FlutterActivity() {
    private var heard: MethodChannel.Result? = null

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 771) return
        val r = heard
        heard = null
        r?.success(if (resultCode == RESULT_OK) data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS) else null)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        fastScreen()
    }

    /** Many phones show an app at 60 pictures a second although the screen can do 90 or 120: ask for the most, so scrolling is smooth. */
    private fun fastScreen() {
        try {
            @Suppress("DEPRECATION")
            val d = (if (Build.VERSION.SDK_INT >= 30) display else windowManager.defaultDisplay) ?: return
            val now = d.mode
            val best = d.supportedModes
                .filter { it.physicalWidth == now.physicalWidth && it.physicalHeight == now.physicalHeight }
                .maxByOrNull { it.refreshRate } ?: return
            if (best.refreshRate > now.refreshRate + 1) {
                val a = window.attributes
                a.preferredDisplayModeId = best.modeId
                window.attributes = a
            }
        } catch (e: Exception) {
            // the phone keeps its own speed
        }
    }

    /** The finger kept in the phone itself: the app only hears yes or no. */
    private fun canFinger(): Boolean {
        if (Build.VERSION.SDK_INT < 29 || !packageManager.hasSystemFeature("android.hardware.fingerprint")) return false
        val m = getSystemService(BiometricManager::class.java) ?: return false
        @Suppress("DEPRECATION")
        val r = if (Build.VERSION.SDK_INT >= 30) m.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_STRONG) else m.canAuthenticate()
        return r == BiometricManager.BIOMETRIC_SUCCESS
    }

    private fun finger(title: String, result: MethodChannel.Result) {
        if (!canFinger()) return result.success(false)
        var said = false
        val say = { ok: Boolean -> if (!said) { said = true; result.success(ok) } }
        val b = BiometricPrompt.Builder(this).setTitle(title).setNegativeButton("Cancel", mainExecutor) { _, _ -> say(false) }
        if (Build.VERSION.SDK_INT >= 30) b.setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG)
        b.build().authenticate(CancellationSignal(), mainExecutor, object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(r: BiometricPrompt.AuthenticationResult?) { say(true) }
            override fun onAuthenticationError(code: Int, text: CharSequence?) { say(false) }
        })
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "maniraj/files").setMethodCallHandler { call, result ->
            when (call.method) {
                "whatsapps" -> result.success(listOf("com.whatsapp", "com.whatsapp.w4b").filter {
                    packageManager.getLaunchIntentForPackage(it) != null
                })
                "canFinger" -> result.success(try { canFinger() } catch (e: Exception) { false })
                "finger" -> try {
                    finger(call.argument<String>("title") ?: "Login", result)
                } catch (e: Exception) {
                    result.error("finger", e.message, null)
                }
                // a call that rings at once; the first time the phone asks for the permission, and that call opens the dialer
                "call" -> try {
                    val n = call.argument<String>("n")!!
                    if (checkSelfPermission(Manifest.permission.CALL_PHONE) == PackageManager.PERMISSION_GRANTED) {
                        startActivity(Intent(Intent.ACTION_CALL, Uri.parse("tel:" + n)))
                        result.success(true)
                    } else {
                        requestPermissions(arrayOf(Manifest.permission.CALL_PHONE), 7)
                        result.success(false)
                    }
                } catch (e: Exception) {
                    result.success(false)
                }
                "install" -> try {
                    val uri = FileProvider.getUriForFile(this, "$packageName.bills", File(call.argument<String>("path")!!))
                    startActivity(Intent(Intent.ACTION_VIEW)
                        .setDataAndType(uri, "application/vnd.android.package-archive")
                        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
                    result.success(true)
                } catch (e: Exception) {
                    result.error("install", e.message, null)
                }
                "send" -> try {
                    val mime = call.argument<String>("mime")!!
                    val uri = FileProvider.getUriForFile(this, "$packageName.bills", File(call.argument<String>("path")!!))
                    val i = Intent(Intent.ACTION_SEND).setType(mime)
                        .putExtra(Intent.EXTRA_STREAM, uri)
                        .setPackage(call.argument<String>("app"))
                    i.clipData = ClipData.newRawUri("", uri)
                    i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    startActivity(i)
                    result.success(true)
                } catch (e: ActivityNotFoundException) {
                    result.success(false)
                } catch (e: Exception) {
                    result.error("file", e.message, null)
                }
                "jpg" -> {
                    val pdf = File(call.argument<String>("pdf")!!)
                    val out = File(call.argument<String>("out")!!)
                    Thread {
                        var why: String? = null
                        try {
                            BillJpg.make(pdf, out, call.argument<Int>("long")!!)
                        } catch (e: Throwable) { // too little memory counts too: the app then makes the usual photo
                            why = e.toString()
                        }
                        runOnUiThread { if (why == null) result.success(true) else result.error("jpg", why, null) }
                    }.start()
                }
                "listen" -> try {
                    heard?.success(null)
                    heard = null
                    @Suppress("DEPRECATION")
                    startActivityForResult(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                        .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                        .putExtra(RecognizerIntent.EXTRA_LANGUAGE, call.argument<String>("lang"))
                        .putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 6)
                        .putExtra(RecognizerIntent.EXTRA_PROMPT, call.argument<String>("prompt")), 771)
                    heard = result
                } catch (e: Exception) {
                    result.error("listen", e.message, null)
                }
                else -> result.notImplemented()
            }
        }
    }
}
''')

open(os.path.join(os.path.dirname(main), 'BillJpg.kt'), 'w').write('package ' + pkg + open('ci/BillJpg.kt').read())

os.makedirs(A + 'res/xml', exist_ok=True)
open(A + 'res/xml/bill_files.xml', 'w').write(
    '<?xml version="1.0" encoding="utf-8"?>\n<paths><cache-path name="bills" path="bills/"/><cache-path name="update" path="update/"/></paths>\n')

M = A + 'AndroidManifest.xml'
s = open(M).read()
if '.bills"' not in s:
    s = s.replace('</application>', '''        <provider android:name="%s.BillFiles" android:authorities="${applicationId}.bills"
            android:exported="false" android:grantUriPermissions="true">
            <meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/bill_files"/>
        </provider>
    </application>''' % pkg, 1)
    assert '<queries>' in s
    s = s.replace('<queries>', '<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>\n    <uses-permission android:name="android.permission.USE_BIOMETRIC"/>\n    <uses-permission android:name="android.permission.CALL_PHONE"/>\n    <queries>', 1)
    s = s.replace('<queries>', '<queries>\n        <package android:name="com.whatsapp"/>\n        <package android:name="com.whatsapp.w4b"/>', 1)
    open(M, 'w').write(s)

for g in ['android/app/build.gradle.kts', 'android/app/build.gradle']:
    if os.path.exists(g):
        q = '("androidx.core:core:1.13.1")' if g.endswith('.kts') else " 'androidx.core:core:1.13.1'"
        open(g, 'a').write('\ndependencies {\n    implementation' + q + '\n}\n')
print('bill files: native code added for', pkg)
