package com.abhicreations.procut

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry
import org.json.JSONObject
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()
    private val pics = Executors.newSingleThreadExecutor()
    private val waves = Executors.newSingleThreadExecutor()
    private lateinit var ch: MethodChannel
    private lateinit var engine: Engine
    private lateinit var studio: Studio
    private val sound = Executors.newSingleThreadExecutor()
    private var film: MethodChannel.Result? = null
    private var filmUri: Uri? = null
    private var filming = false
    private var person: Pair<MethodChannel.Result, Uri>? = null
    private var personUri: Uri? = null
    private var producer: TextureRegistry.SurfaceProducer? = null
    private var pick: MethodChannel.Result? = null
    private var rec: MediaRecorder? = null
    private var recFile: File? = null
    private var recWait: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "procut")
        engine = Engine(applicationContext) { m -> main.post { ch.invokeMethod("event", m) } }
        Studio.tidy(applicationContext)
        studio = Studio(applicationContext) { m -> main.post { ch.invokeMethod("event", m) } }
        // A player that was stopped may hold its screen for a while; the next one gets a new screen.
        engine.renew = {
            val old = producer
            if (old != null) {
                val n = newProducer(flutterEngine)
                n.setSize(old.width, old.height)
                engine.setSurface(n.surface, old.width, old.height)
                ch.invokeMethod("event", mapOf("ev" to "texture", "id" to n.id()))
                main.postDelayed({ runCatching { old.release() } }, 6000)
            }
        }
        ch.setMethodCallHandler { c, r ->
            try {
                when (c.method) {
                    "dir" -> r.success(filesDir.path)
                    "texture" -> {
                        val w = c.argument<Int>("w")!!
                        val h = c.argument<Int>("h")!!
                        val p = producer ?: newProducer(flutterEngine)
                        p.setSize(w, h)
                        engine.setSurface(p.surface, w, h)
                        r.success(p.id())
                    }
                    "load" -> { engine.load(c.argument<String>("json")!!, c.argument<Number>("at")!!.toLong()); r.success(null) }
                    "looks" -> { engine.looks(c.argument<String>("json")!!); r.success(null) }
                    "play" -> { engine.play(); r.success(null) }
                    "pause" -> { engine.pause(); r.success(null) }
                    "seek" -> { engine.seek((c.arguments as Number).toLong()); r.success(null) }
                    "scrub" -> { engine.scrub(c.arguments as Boolean); r.success(null) }
                    "close" -> { engine.release(); r.success(null) }
                    "caps" -> bg(r) { engine.caps() }
                    "export" -> {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        engine.export(c.argument<String>("json")!!, c.argument<Int>("fps")!!, c.argument<Int>("bitrate")!!, c.argument<Boolean>("hevc")!!, c.argument<String>("name")!!)
                        r.success(null)
                    }
                    "exportDone" -> { window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); r.success(null) }
                    "cancelExport" -> { engine.cancelExport(); window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); r.success(null) }
                    "pick" -> openPicker(c.arguments as String, r)
                    "probe" -> bg(r) { Media.probe(applicationContext, Uri.parse(c.arguments as String)) }
                    "thumb" -> bg(r, pics) { Media.thumb(applicationContext, c.argument<String>("uri")!!, c.argument<Boolean>("image")!!, c.argument<Number>("ms")!!.toLong(), c.argument<Int>("size")!!) }
                    "wave" -> waves.execute { val x = Media.wave(applicationContext, c.arguments as String); main.post { r.success(x) } }
                    "freeze" -> bg(r) { Media.freeze(applicationContext, c.argument<String>("uri")!!, c.argument<Number>("ms")!!.toLong()) }
                    "hear" -> { hear(c.argument<String>("uri")!!, c.argument<Number>("from")!!.toInt(), c.argument<Number>("to")!!.toInt()); r.success(null) }
                    "hearStop" -> { hearStop(); r.success(null) }
                    "recStart" -> startRec(r)
                    "recStop" -> r.success(stopRec())
                    "sOpen" -> bg(r, sound) { studio.open(c.arguments as String) }
                    "sPlay" -> { hearStop(); studio.play(JSONObject(c.argument<String>("json")!!), c.argument<Number>("at")!!.toLong()); r.success(null) }
                    "sSet" -> { studio.set(JSONObject(c.arguments as String)); r.success(null) }
                    "sStop" -> { studio.stop(); r.success(null) }
                    "sParts" -> bg(r, sound) { studio.parts(c.argument<String>("uri")!!, c.argument<Int>("len")!!, c.argument<Int>("most")!!) }
                    "sSync" -> bg(r, sound) { studio.sync(c.argument<String>("video")!!, c.argument<Number>("from")!!.toLong(), c.argument<Number>("to")!!.toLong(), c.argument<String>("song")!!) }
                    "sSave" -> bg(r, sound) {
                        val f = File(c.argument<String>("path")!!)
                        studio.save(JSONObject(c.argument<String>("json")!!), f.extension, c.argument<Int>("kbps")!!, f); f.length()
                    }
                    "sPhone" -> bg(r, sound) { studio.toPhone(File(c.argument<String>("path")!!), c.argument<String>("name")!!, c.argument<String>("place")!!).toString() }
                    "sCanSet" -> r.success(android.provider.Settings.System.canWrite(this))
                    "sAskSet" -> { startActivity(Intent(android.provider.Settings.ACTION_MANAGE_WRITE_SETTINGS, Uri.parse("package:$packageName"))); r.success(null) }
                    "sSetRing" -> bg(r, sound) { studio.makeRing(Uri.parse(c.argument<String>("uri")!!), c.argument<String>("place")!!); true }
                    "sPerson" -> {
                        person = r to Uri.parse(c.arguments as String)
                        startActivityForResult(Intent(Intent.ACTION_PICK, android.provider.ContactsContract.Contacts.CONTENT_URI), 74)
                    }
                    "mic" -> r.success(studio.micName())
                    "sRec" -> if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) { recWait = r; recStudio = true; requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 72) } else { studio.recStart(); window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); r.success(true) }
                    "sRecPause" -> { studio.recPause(c.arguments as Boolean); r.success(null) }
                    "sRecStop" -> { window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); bg(r, sound) { studio.recStop() } }
                    "film" -> {
                        val v = android.content.ContentValues().apply {
                            put(MediaStore.Video.Media.DISPLAY_NAME, "Reel_${System.currentTimeMillis()}.mp4"); put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
                            put(MediaStore.Video.Media.RELATIVE_PATH, "DCIM/ProCut")
                        }
                        val u = contentResolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, v)
                        film = r; filmUri = u; filming = true
                        runCatching { startActivityForResult(Intent(MediaStore.ACTION_VIDEO_CAPTURE).putExtra(MediaStore.EXTRA_OUTPUT, u).putExtra(MediaStore.EXTRA_VIDEO_QUALITY, 1).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION), 73) }
                            .onFailure { filming = false; film = null; u?.let { x -> contentResolver.delete(x, null, null) }; r.error("procut", "No camera app was found", null) }
                    }
                    "pic" -> bg(r) { Pics.shrink(applicationContext, c.argument<String>("uri")!!, c.argument<Int>("w")!!, c.argument<Int>("h")!!, c.argument<Number>("want")!!.toLong(), c.argument<String>("kind")!!) }
                    "picSize" -> bg(r) { Pics.bytes(applicationContext, Uri.parse(c.arguments as String)) }
                    "picSave" -> bg(r) { Pics.toGallery(applicationContext, c.argument<String>("path")!!, c.argument<String>("name")!!).toString() }
                    "shareAll" -> {
                        val l = ArrayList(c.argument<List<String>>("uris")!!.map { Uri.parse(it) })
                        val i = (if (l.size == 1) Intent(Intent.ACTION_SEND).putExtra(Intent.EXTRA_STREAM, l[0]) else Intent(Intent.ACTION_SEND_MULTIPLE).putParcelableArrayListExtra(Intent.EXTRA_STREAM, l)).setType(c.argument<String>("type")).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        i.clipData = android.content.ClipData.newRawUri("", l[0]).apply { for (k in 1 until l.size) addItem(android.content.ClipData.Item(l[k])) }
                        startActivity(Intent.createChooser(i, "Share")); r.success(null)
                    }
                    "share" -> {
                        val i = Intent(Intent.ACTION_SEND).setType("video/mp4").putExtra(Intent.EXTRA_STREAM, Uri.parse(c.arguments as String)).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        startActivity(Intent.createChooser(i, "Share")); r.success(null)
                    }
                    "view" -> {
                        startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(Uri.parse(c.arguments as String), "video/mp4").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)); r.success(null)
                    }
                    else -> r.notImplemented()
                }
            } catch (e: Exception) {
                android.util.Log.e("ProCut", c.method, e)
                r.error("procut", e.message ?: e.toString(), null)
            }
        }
    }

    private fun newProducer(f: FlutterEngine) = f.renderer.createSurfaceProducer().also { n ->
        producer = n
        n.setCallback(object : TextureRegistry.SurfaceProducer.Callback {
            override fun onSurfaceAvailable() { if (producer === n) engine.setSurface(n.surface, n.width, n.height) }
            override fun onSurfaceCleanup() { if (producer === n) engine.setSurface(null, 0, 0) }
        })
    }

    private fun bg(r: MethodChannel.Result, on: java.util.concurrent.Executor = io, f: () -> Any?) = on.execute {
        val x = runCatching(f)
        main.post { x.onSuccess { r.success(it) }.onFailure { r.error("procut", it.message, null) } }
    }

    private fun openPicker(kind: String, r: MethodChannel.Result) {
        pick?.success(emptyList<Any>())
        pick = r
        val pics = kind == "photos"
        val i = if ((kind == "media" || pics) && Build.VERSION.SDK_INT >= 33) Intent(MediaStore.ACTION_PICK_IMAGES).putExtra(MediaStore.EXTRA_PICK_IMAGES_MAX, minOf(50, MediaStore.getPickImagesMaxLimit())).apply { if (pics) type = "image/*" }
        else Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).putExtra(Intent.EXTRA_ALLOW_MULTIPLE, kind != "photo").apply {
            when (kind) {
                "audio" -> { type = "*/*"; putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("audio/*", "video/*")) }
                "photo", "photos" -> type = "image/*"
                else -> { type = "*/*"; putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("video/*", "image/*")) }
            }
        }
        startActivityForResult(i, 71)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 73) {
            filming = false; hearStop()
            val r = film ?: return
            val u = data?.data ?: filmUri
            film = null
            bg(r) { val m = if (resultCode == Activity.RESULT_OK && u != null) Media.probe(applicationContext, u) else null; if (m == null) filmUri?.let { runCatching { contentResolver.delete(it, null, null) } }; m }
            return
        }
        if (requestCode == 74) {
            personUri = data?.data
            if (resultCode != Activity.RESULT_OK || personUri == null) { person?.first?.success(null); person = null; return }
            if (checkSelfPermission(Manifest.permission.WRITE_CONTACTS) != PackageManager.PERMISSION_GRANTED) requestPermissions(arrayOf(Manifest.permission.READ_CONTACTS, Manifest.permission.WRITE_CONTACTS), 75) else givePerson()
            return
        }
        if (requestCode != 71) return
        val r = pick ?: return
        pick = null
        val list = ArrayList<Uri>()
        if (resultCode == Activity.RESULT_OK && data != null) {
            val cd = data.clipData
            if (cd != null) for (i in 0 until cd.itemCount) list.add(cd.getItemAt(i).uri) else data.data?.let { list.add(it) }
        }
        for (u in list) runCatching { contentResolver.takePersistableUriPermission(u, Intent.FLAG_GRANT_READ_URI_PERMISSION) }
        bg(r) { list.mapNotNull { Media.probe(applicationContext, it) } }
    }

    private var recStudio = false

    /** This ringtone for one person only. */
    private fun givePerson() {
        val (r, tone) = person ?: return
        person = null
        val who = personUri ?: return r.success(null)
        bg(r) {
            val id = who.lastPathSegment!!.toLong()
            val at = android.content.ContentUris.withAppendedId(android.provider.ContactsContract.Contacts.CONTENT_URI, id)
            contentResolver.update(at, android.content.ContentValues().apply { put(android.provider.ContactsContract.Contacts.CUSTOM_RINGTONE, tone.toString()) }, null, null)
            contentResolver.query(at, arrayOf(android.provider.ContactsContract.Contacts.DISPLAY_NAME), null, null, null)?.use { if (it.moveToFirst()) it.getString(0) else null } ?: "contact"
        }
    }

    private var ear: android.media.MediaPlayer? = null
    private val earEnd = Runnable { hearStop(); ch.invokeMethod("event", mapOf("ev" to "hearEnd")) }

    /** Plays a part of a sound in the music page. */
    private fun hear(uri: String, from: Int, to: Int) {
        hearStop()
        val m = android.media.MediaPlayer()
        ear = m
        m.setDataSource(this, Uri.parse(uri))
        m.setOnPreparedListener {
            if (ear !== m) return@setOnPreparedListener
            m.setOnSeekCompleteListener { if (ear === m) { m.start(); main.postDelayed(earEnd, (to - from).coerceAtLeast(100).toLong()) } }
            m.seekTo(from.toLong(), android.media.MediaPlayer.SEEK_CLOSEST)
        }
        m.setOnErrorListener { _, _, _ -> earEnd.run(); true }
        m.prepareAsync()
    }

    private fun hearStop() { main.removeCallbacks(earEnd); ear?.let { runCatching { it.release() } }; ear = null }

    private fun startRec(r: MethodChannel.Result) {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            recWait = r
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 72)
            return
        }
        val f = File(File(filesDir, "media").apply { mkdirs() }, "voice_${System.currentTimeMillis()}.m4a")
        @Suppress("DEPRECATION")
        val m = if (Build.VERSION.SDK_INT >= 31) MediaRecorder(this) else MediaRecorder()
        m.setAudioSource(MediaRecorder.AudioSource.MIC)
        m.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
        m.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
        m.setAudioSamplingRate(44100)
        m.setAudioEncodingBitRate(160_000)
        m.setOutputFile(f.path)
        m.prepare(); m.start()
        rec = m; recFile = f
        r.success(true)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 75) {
            if (checkSelfPermission(Manifest.permission.WRITE_CONTACTS) == PackageManager.PERMISSION_GRANTED) givePerson() else { person?.first?.success(null); person = null }
            return
        }
        if (requestCode != 72) return
        val r = recWait ?: return
        recWait = null
        if (recStudio) {
            recStudio = false
            r.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED && runCatching { studio.recStart() }.isSuccess)
            return
        }
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) runCatching { startRec(r) }.onFailure { r.success(false) } else r.success(false)
    }

    private fun stopRec(): String? {
        val m = rec ?: return null
        rec = null
        val ok = runCatching { m.stop() }.isSuccess
        m.release()
        return if (ok) recFile?.let { Uri.fromFile(it).toString() } else null
    }

    override fun onStop() {
        if (rec == null) engine.pause()
        if (!filming) hearStop()
        studio.stop()
        super.onStop()
    }

    override fun onDestroy() {
        studio.stop(); studio.recStop(); engine.cancelExport(); engine.release(); producer?.release()
        super.onDestroy()
    }
}
