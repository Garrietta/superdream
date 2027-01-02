package io.github.garrietta.reverie

import android.app.Activity
import android.app.AlertDialog
import android.content.ContentValues
import android.content.DialogInterface
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.CombinedVibration
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.VibratorManager
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.text.InputType
import android.view.Choreographer
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.Surface
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.view.WindowManager
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.Toast
import android.window.OnBackInvokedDispatcher
import androidx.core.util.Consumer
import androidx.window.java.layout.WindowInfoTrackerCallbackAdapter
import androidx.window.layout.FoldingFeature
import androidx.window.layout.WindowInfoTracker
import androidx.window.layout.WindowLayoutInfo
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.concurrent.thread
import kotlin.math.abs

class MainActivity : Activity(), SurfaceHolder.Callback, Choreographer.FrameCallback {
    private lateinit var screen: SurfaceView
    private lateinit var home: HomeView
    private lateinit var models: ModelsView
    private val vibrator by lazy { getSystemService(VibratorManager::class.java) }
    private var started = false; private var visible = false; private var playing = false; private var keys = 0; private var stickX = 0f; private var stickY = 0f
    private var fold = FloatArray(4); private var older = false
    private val folds by lazy { WindowInfoTrackerCallbackAdapter(WindowInfoTracker.getOrCreate(this)) }
    private val foldListener = Consumer<WindowLayoutInfo> { info ->
        val f = info.displayFeatures.filterIsInstance<FoldingFeature>().firstOrNull { it.isSeparating }?.bounds
        fold = if (f == null) FloatArray(4) else floatArrayOf(f.left.toFloat(), f.top.toFloat(), f.right.toFloat(), f.bottom.toFloat()); edges()
    }

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        window.setDecorFitsSystemWindows(false)
        screen = SurfaceView(this).apply { holder.addCallback(this@MainActivity); isFocusable = true; isFocusableInTouchMode = true }
        home = HomeView(this, ::pick, { ask("download") }, { ask("cancel") }, ::play, ::share, { smooth = !smooth; pace() }, { calm = !calm; camera() }, ::openModels, ::checkLight)
        models = ModelsView(this, ::model, ::pickModels, { startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), 3) }, ::askLink, ::closeModels).apply { visibility = View.GONE }
        setContentView(FrameLayout(this).apply { addView(screen, MATCH_PARENT, MATCH_PARENT); addView(home, MATCH_PARENT, MATCH_PARENT); addView(models, MATCH_PARENT, MATCH_PARENT) })
        screen.setOnTouchListener { _, e -> touch(e); true }
        window.decorView.setOnApplyWindowInsetsListener { v, i -> v.post { edges() }; v.onApplyWindowInsets(i) }
        onBackInvokedDispatcher.registerOnBackInvokedCallback(OnBackInvokedDispatcher.PRIORITY_DEFAULT) { back() }
        home.say("Getting ready…")
        thread {
            val result = runCatching { Triple(Files.unpack(this).also { a -> runCatching { older = Files.choose(this, a) } }, Files.certificates(this), Files.support(this).apply { mkdirs() }) }
            runOnUiThread {
                result.onFailure { home.fail("Couldn’t unpack the app: ${it.message}") }.onSuccess { (assets, certificates, support) -> begin(assets, certificates, support) }
            }
        }
    }
    private fun begin(assets: File, certificates: File, support: File) {
        val bad = Game.start(support.path, assets.path, cacheDir.path, certificates.path, Files.log(this).path, BuildConfig.VERSION_NAME)
        if (bad != null) { home.fail("This phone’s graphics can’t run Reverie. $bad"); return }
        started = true; Game.active(visible); pace(); camera(); power.addThermalStatusListener(mainExecutor, heat); val h = screen.holder; if (h.surface.isValid) surfaceChanged(h, 0, screen.width, screen.height); edges(); ask("status"); if (older) home.note("The graphics of this version crashed on this phone, so the ones from before are in use. Please share the log.")
    }

    // The loop
    override fun doFrame(nanos: Long) {
        if (!visible) return; Choreographer.getInstance().postFrameCallback(this); if (!started) return
        val rate = display?.refreshRate?.toDouble() ?: 60.0; val now = nanos / 1e9
        Game.frame(now, now + 1 / rate, rate); Game.events()?.let { handle(JSONArray(it)) }
    }
    private fun handle(list: JSONArray) {
        for (i in 0 until list.length()) { val e = list.getJSONObject(i)
            when (e.getString("event")) {
                "status" -> home.status(e.optTrue("rom"), e.optTrue("pack"), e.optTrue("busy"), e.optTrue("checking"))
                "progress" -> home.progress(e.getLong("bytes"), e.getLong("all"))
                "installed" -> home.note("Graphics installed.")
                "cancelled" -> home.note("Download stopped.")
                "imported" -> if (!e.optTrue("emerald")) home.fail("That isn’t the Emerald version this app knows. It needs the original English release (SHA-1 f3ae0881…).") else home.note("${e.getString("title")} added.")
                "error" -> home.fail(e.getString("text"))
                "models" -> models.show(e)
                "alert" -> alert(e)
                "library" -> leave()
                "light" -> keepLight(e)
                "sound" -> Game.sound(e.optTrue("on"))
                "awake" -> awake(e.optTrue("on"))
                "open" -> startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(e.getString("url"))))
                "say" -> screen.announceForAccessibility(e.getString("text"))
                "tick" -> buzz(VibrationEffect.createOneShot(maxOf(8, (e.getDouble("seconds") * 1000).toLong()), (e.getDouble("force") * 255).toInt().coerceIn(1, 255)))
                "wave" -> wave(e.getJSONArray("levels"), e.getDouble("delay"))
                "still" -> vibrator.cancel()
            } }
    }
    private fun JSONObject.optTrue(k: String) = when (val v = opt(k)) { is Boolean -> v; is Number -> v.toInt() != 0; else -> false }
    private fun buzz(e: VibrationEffect) = vibrator.vibrate(CombinedVibration.createParallel(e))
    private fun wave(levels: JSONArray, delay: Double) {
        val n = levels.length(); if (n == 0 || (0 until n).all { levels.getInt(it) == 0 }) return; val wait = (delay * 1000).toLong().coerceIn(0, 200)
        val times = LongArray(n + 1) { if (it == 0) wait else 10L }; val force = IntArray(n + 1) { if (it == 0) 0 else levels.getInt(it - 1) }; buzz(VibrationEffect.createWaveform(times, force, -1))
    }
    private fun ask(what: String, build: JSONObject.() -> Unit = {}) { if (started) Game.ask(JSONObject().put("do", what).apply(build).toString()) }
    private fun alert(e: JSONObject) {
        val names = e.getJSONArray("buttons"); val n = names.length()
        AlertDialog.Builder(this).setTitle(e.getString("title")).setCancelable(false).apply {
            if (n <= 3) {
                setMessage(e.getString("message"))
                for (i in 0 until n) { val name = names.getString(i); val act = { _: DialogInterface, _: Int -> ask("choose") { put("index", i) } }; when (i) { 0 -> setPositiveButton(name, act); 1 -> setNegativeButton(name, act); else -> setNeutralButton(name, act) } }
            }
            else setItems(Array(n) { names.getString(it) }) { _, i -> ask("choose") { put("index", i) } }
        }.show()
    }

    // Home and game
    private fun play() {
        // The first start prepares many shaders and holds the screen still, so say so before it begins.
        if (playing) return; playing = true; home.say("Opening the game…"); hideBars(); awake(true)
        screen.postDelayed({ ask("play"); home.visibility = View.GONE; home.say(""); screen.requestFocus() }, 80)
        screen.removeCallbacks(proven); screen.postDelayed(proven, 60_000)
    }
    private val proven = Runnable { if (playing && visible) thread { runCatching { Files.worked(this) } } }
    private fun leave() { screen.removeCallbacks(proven); ask("leave"); playing = false; home.visibility = View.VISIBLE; Game.sound(false); awake(false); window.insetsController?.show(WindowInsets.Type.systemBars()); ask("status") }
    private fun back() { if (playing) leave() else if (models.visibility == View.VISIBLE) models.back() else finish() }

    // Light check: one picture with the same place drawn in six ways, for finding faults in the light on this phone.
    private fun checkLight() {
        AlertDialog.Builder(this).setTitle("Light check").setMessage("Opens your game where you left it. Wait there without touching the screen for about 15 seconds. The app then saves one picture, with the place drawn in six ways, to your photos.")
            .setPositiveButton("Start") { _, _ -> ask("light"); play() }.setNegativeButton("Cancel", null).show()
    }
    private fun keepLight(e: JSONObject) {
        val files = e.getJSONArray("files"); val names = e.getJSONArray("names")
        thread {
            val r = runCatching {
                val shots = List(files.length()) { File(files.getString(it)) }; val first = BitmapFactory.decodeFile(shots[0].path); val w = 900; val h = first.height * w / first.width; val across = if (w > h) 2 else 3; val rows = (shots.size + across - 1) / across; val bar = 56
                val sheet = Bitmap.createBitmap(w * across, (h + bar) * rows, Bitmap.Config.ARGB_8888); val c = Canvas(sheet); c.drawColor(Color.BLACK); val ink = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply { color = Color.WHITE; textSize = 36f }
                for ((i, f) in shots.withIndex()) { val b = if (i == 0) first else BitmapFactory.decodeFile(f.path); val x = i % across * w; val y = i / across * (h + bar); c.drawText("${i + 1}. ${names.getString(i)}", x + 16f, y + 40f, ink); c.drawBitmap(b, null, Rect(x, y + bar, x + w, y + bar + h), ink); f.delete() }
                val v = ContentValues().apply { put(MediaStore.Images.Media.DISPLAY_NAME, "Reverie light check ${System.currentTimeMillis() / 1000}.jpg"); put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg"); put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/Reverie") }
                val u = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, v)!!; contentResolver.openOutputStream(u)!!.use { sheet.compress(Bitmap.CompressFormat.JPEG, 90, it) }
            }
            runOnUiThread { Toast.makeText(this, r.fold({ "Light check saved to your photos" }, { "Couldn’t save the light check: ${it.message}" }), Toast.LENGTH_LONG).show() }
        }
    }

    // The player's own models
    private val incoming by lazy { File(filesDir, "Incoming models") }
    private fun model(what: String, build: JSONObject.() -> Unit) = ask("models") { put("act", what); build() }
    private fun openModels() { models.visibility = View.VISIBLE; awake(true); model("open") {} }
    private fun closeModels() { models.visibility = View.GONE; awake(false); model("close") {}; ask("status") }
    private fun pickModels() = startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*").putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true), 2)
    private fun askLink() {
        val field = EditText(this).apply { hint = "https://github.com/owner/project"; inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_URI }
        AlertDialog.Builder(this).setTitle("Public GitHub link").setMessage("The app reads the list of .glb files there and downloads only those you choose.").setView(field)
            .setPositiveButton("Look") { _, _ -> model("scan") { put("kind", "github"); put("paths", JSONArray().put(field.text.toString().trim())) } }.setNegativeButton("Cancel", null).show()
    }
    /** Copies what was picked into the app, where the importer can read it again and again. */
    private fun bring(picked: List<Uri>, tree: Boolean) {
        models.copying(0, 0)
        thread {
            val r = runCatching {
                incoming.deleteRecursively(); incoming.mkdirs(); val found = ArrayList<Pair<Uri, String>>()
                if (tree) walk(picked[0], DocumentsContract.getTreeDocumentId(picked[0]), "", found, 0) else for (u in picked) found.add(u to (nameOf(u) ?: "model.glb"))
                val good = found.filter { (_, n) -> n.substringAfterLast('.').lowercase() in (if (tree) listOf("glb") else listOf("glb", "zip", "dreampack", "prismpack")) }
                require(good.isNotEmpty()) { "There are no .glb files in what you chose. Other model formats have to be turned into .glb first, for example with Blender." }
                val single = good.singleOrNull()?.second?.substringAfterLast('.')?.lowercase(); require(single != null || good.all { it.second.lowercase().endsWith(".glb") }) { "Choose either .glb files or one .zip." }
                val out = ArrayList<String>(); val taken = HashSet<String>()
                for ((i, f) in good.withIndex()) {
                    runOnUiThread { models.copying(i, good.size) }; var name = f.second.split('/').joinToString("/") { it.replace(Regex("""[\\\p{Cntrl}]"""), "_").trimStart('.').ifEmpty { "_" } }
                    while (!taken.add(name.lowercase())) name = name.substringBeforeLast('.') + "_." + name.substringAfterLast('.')
                    val to = File(incoming, name); to.parentFile?.mkdirs(); contentResolver.openInputStream(f.first)!!.use { a -> to.outputStream().use { a.copyTo(it, 1 shl 18) } }; out.add(to.path)
                }
                (if (tree) "folder" else if (single == "zip") "zip" else if (single == "glb" || single == null) "files" else "pack") to (if (tree) listOf(incoming.path) else out)
            }
            runOnUiThread { r.onSuccess { (kind, paths) -> models.copied(); model("scan") { put("kind", kind); put("paths", JSONArray(paths)) } }.onFailure { incoming.deleteRecursively(); models.fail(it.message ?: "Couldn’t read those files.") } }
        }
    }
    private fun walk(tree: Uri, id: String, at: String, out: ArrayList<Pair<Uri, String>>, depth: Int) {
        if (depth > 12 || out.size > 20_000) return
        contentResolver.query(DocumentsContract.buildChildDocumentsUriUsingTree(tree, id), arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID, DocumentsContract.Document.COLUMN_DISPLAY_NAME, DocumentsContract.Document.COLUMN_MIME_TYPE), null, null, null)?.use { c ->
            while (c.moveToNext()) { val child = c.getString(0); val name = c.getString(1) ?: continue
                if (c.getString(2) == DocumentsContract.Document.MIME_TYPE_DIR) walk(tree, child, "$at$name/", out, depth + 1) else if (name.lowercase().endsWith(".glb")) out.add(DocumentsContract.buildDocumentUriUsingTree(tree, child) to at + name) }
        }
    }
    private fun nameOf(u: Uri) = contentResolver.query(u, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { if (it.moveToFirst()) it.getString(0) else null }
    private fun awake(on: Boolean) { if (on) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) }
    private fun hideBars() = window.insetsController?.run { systemBarsBehavior = WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE; hide(WindowInsets.Type.systemBars()) }
    private fun pick() = startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"), 1)
    override fun onActivityResult(request: Int, result: Int, data: Intent?) {
        super.onActivityResult(request, result, data)
        if (result == RESULT_OK && request == 2) { val many = data?.clipData; bring(if (many != null) List(many.itemCount) { many.getItemAt(it).uri } else listOfNotNull(data?.data).ifEmpty { return }, false); return }
        if (result == RESULT_OK && request == 3) { bring(listOf(data?.data ?: return), true); return }
        val u = data?.data ?: return; if (request != 1 || result != RESULT_OK) return; home.say("Checking the game…")
        thread {
            val r = runCatching {
                val name = nameOf(u) ?: "game.gba"
                val to = File(File(cacheDir, "import").apply { deleteRecursively(); mkdirs() }, name.replace('/', '_')); var n = 0L
                contentResolver.openInputStream(u)!!.use { i -> to.outputStream().use { o -> val b = ByteArray(1 shl 16); while (true) { val k = i.read(b); if (k < 0) break; n += k; require(n <= 33_554_432) { "That file is too large to be a cartridge. Choose the .gba file itself, not an archive." }; o.write(b, 0, k) } } }
                to
            }
            runOnUiThread { r.onSuccess { f -> ask("import") { put("path", f.path) } }.onFailure { home.fail(it.message ?: "Couldn’t read that file.") } }
        }
    }
    private fun share() {
        startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, "Reverie ${BuildConfig.VERSION_NAME}, ${Build.MANUFACTURER} ${Build.MODEL}, Android ${Build.VERSION.RELEASE}\n\n${Files.report(this)}"), "Share the log"))
    }

    // Window
    override fun surfaceCreated(h: SurfaceHolder) {}
    override fun surfaceChanged(h: SurfaceHolder, format: Int, w: Int, height: Int) { if (started && w > 0 && height > 0) {
        rate(h.surface)
        Game.window(h.surface, w, height, resources.displayMetrics.density); edges()
    } }
    /** 60 pictures a second keep the phone cool. Everything the screen can do is the player's choice. */
    private fun rate(s: Surface) { if (!s.isValid) return; val top = display?.supportedModes?.maxOfOrNull { it.refreshRate } ?: 60f; s.setFrameRate(if (smooth) top else 60f, Surface.FRAME_RATE_COMPATIBILITY_FIXED_SOURCE) }
    private val settings by lazy { getSharedPreferences("settings", MODE_PRIVATE) }
    private var smooth: Boolean get() = settings.getBoolean("smooth", false); set(v) { settings.edit().putBoolean("smooth", v).apply() }
    private var calm: Boolean get() = settings.getBoolean("calm", true); set(v) { settings.edit().putBoolean("calm", v).apply() }
    private fun camera() { ask("camera") { put("calm", calm) }; home.camera(calm) }
    private fun pace() { ask("pace") { put("fps", if (smooth) 120 else 60); put("full", smooth) }; home.pace(smooth); if (screen.holder.surface.isValid) rate(screen.holder.surface) }
    private val power by lazy { getSystemService(PowerManager::class.java) }
    private val heat = PowerManager.OnThermalStatusChangedListener { warm(it) }
    private fun warm(level: Int) = ask("heat") { put("level", level); put("saving", power.isPowerSaveMode) }
    override fun surfaceDestroyed(h: SurfaceHolder) { if (started) Game.window(null, 0, 0, 1f) }
    private fun edges() {
        if (!started) return; val i = window.decorView.rootWindowInsets ?: return; val c = i.getInsetsIgnoringVisibility(WindowInsets.Type.displayCutout())
        Game.insets(c.left.toFloat(), c.top.toFloat(), c.right.toFloat(), c.bottom.toFloat(), fold[0], fold[1], fold[2], fold[3])
    }
    override fun onStart() { super.onStart(); folds.addWindowLayoutInfoListener(this, mainExecutor, foldListener) }
    override fun onStop() { folds.removeWindowLayoutInfoListener(foldListener); super.onStop() }
    override fun onResume() { super.onResume(); visible = true; if (started) Game.active(true); if (playing) hideBars(); Choreographer.getInstance().run { removeFrameCallback(this@MainActivity); postFrameCallback(this@MainActivity) } }
    override fun onPause() { visible = false; if (started) { Game.active(false); Game.events()?.let { handle(JSONArray(it)) }; Game.sound(false) }; super.onPause() }
    override fun onWindowFocusChanged(has: Boolean) { super.onWindowFocusChanged(has); if (has && playing) hideBars() }

    // Input
    private fun touch(e: MotionEvent) {
        if (!started || !playing) return; val t = e.eventTime / 1000.0
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN, MotionEvent.ACTION_POINTER_DOWN -> { val i = e.actionIndex; Game.touch(e.getPointerId(i), 0, e.getX(i), e.getY(i), t) }
            MotionEvent.ACTION_MOVE -> for (i in 0 until e.pointerCount) Game.touch(e.getPointerId(i), 1, e.getX(i), e.getY(i), t)
            MotionEvent.ACTION_UP, MotionEvent.ACTION_POINTER_UP -> { val i = e.actionIndex; Game.touch(e.getPointerId(i), if (e.flags and MotionEvent.FLAG_CANCELED != 0) 3 else 2, e.getX(i), e.getY(i), t) }
            MotionEvent.ACTION_CANCEL -> for (i in 0 until e.pointerCount) Game.touch(e.getPointerId(i), 3, e.getX(i), e.getY(i), t)
        }
    }
    private fun bit(code: Int) = when (code) {
        KeyEvent.KEYCODE_BUTTON_A -> 1; KeyEvent.KEYCODE_BUTTON_B -> 2; KeyEvent.KEYCODE_BUTTON_SELECT -> 4; KeyEvent.KEYCODE_BUTTON_START -> 8
        KeyEvent.KEYCODE_DPAD_RIGHT -> 16; KeyEvent.KEYCODE_DPAD_LEFT -> 32; KeyEvent.KEYCODE_DPAD_UP -> 64; KeyEvent.KEYCODE_DPAD_DOWN -> 128; KeyEvent.KEYCODE_BUTTON_R1 -> 256; KeyEvent.KEYCODE_BUTTON_L1 -> 512; else -> 0
    }
    override fun dispatchKeyEvent(e: KeyEvent): Boolean {
        val b = bit(e.keyCode); if (!playing || b == 0) return super.dispatchKeyEvent(e)
        keys = if (e.action == KeyEvent.ACTION_DOWN) keys or b else keys and b.inv(); Game.pad(keys, stickX, stickY); return true
    }
    override fun onGenericMotionEvent(e: MotionEvent): Boolean {
        if (!playing || !e.isFromSource(InputDevice.SOURCE_JOYSTICK)) return super.onGenericMotionEvent(e)
        fun flat(v: Float) = if (abs(v) < 0.2f) 0f else v
        stickX = flat(e.getAxisValue(MotionEvent.AXIS_X)); stickY = flat(e.getAxisValue(MotionEvent.AXIS_Y)); val x = e.getAxisValue(MotionEvent.AXIS_HAT_X); val y = e.getAxisValue(MotionEvent.AXIS_HAT_Y)
        keys = keys and 0xF0.inv() or (if (x > 0.5f) 16 else if (x < -0.5f) 32 else 0) or (if (y > 0.5f) 128 else if (y < -0.5f) 64 else 0); Game.pad(keys, stickX, stickY); return true
    }
}
