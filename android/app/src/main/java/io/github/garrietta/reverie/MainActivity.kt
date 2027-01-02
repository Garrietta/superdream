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
import android.view.ViewGroup
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.view.WindowManager
import android.widget.ArrayAdapter
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ListView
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
    private lateinit var people: ModelsView; private var roster = listOf<Pair<Int, String>>()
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
        home = HomeView(this, ::pick, { ask("download") }, { ask("cancel") }, ::play, ::share, { smooth = !smooth; pace() }, { calm = !calm; camera() }, { size = (size + 1) % sizes.size; stature() }, ::openModels, ::openPeople, ::checkLight)
        models = ModelsView(this, ::model, ::pickModels, { startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), 3) }, ::askLink, ::closeModels).apply { visibility = View.GONE }
        people = ModelsView(this, ::person, { pickFiles(4) }, { startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), 5) }, {}, ::closePeople, true, ::askWho, ::askDrop).apply { visibility = View.GONE }
        setContentView(FrameLayout(this).apply { addView(screen, MATCH_PARENT, MATCH_PARENT); addView(home, MATCH_PARENT, MATCH_PARENT); addView(models, MATCH_PARENT, MATCH_PARENT); addView(people, MATCH_PARENT, MATCH_PARENT) })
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
        started = true; Game.active(visible); pace(); camera(); stature(); power.addThermalStatusListener(mainExecutor, heat); val h = screen.holder; if (h.surface.isValid) surfaceChanged(h, 0, screen.width, screen.height); edges(); ask("status"); if (older) home.note("The graphics of this version crashed on this phone, so the ones from before are in use. Please share the log.")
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
                "people" -> people.show(e)
                "roster" -> roster = e.getJSONArray("people").let { l -> List(l.length()) { l.getJSONObject(it).run { getInt("id") to getString("name") } } }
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
    private fun back() { if (playing) leave() else if (models.visibility == View.VISIBLE) models.back() else if (people.visibility == View.VISIBLE) people.back() else finish() }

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
    private fun pickModels() = pickFiles(2)
    private fun pickFiles(request: Int) = startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*").putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true), request)

    // The player's own people
    private val arrivals by lazy { File(filesDir, "Incoming people") }
    private fun person(what: String, build: JSONObject.() -> Unit) = ask("people") { put("act", what); build() }
    private fun openPeople() { people.visibility = View.VISIBLE; awake(true); person("open") {} }
    private fun closePeople() { people.visibility = View.GONE; awake(false); person("close") {}; thread { arrivals.deleteRecursively() }; ask("status") }
    /** One model may stand for several people or things. */
    private fun askWho(id: String, file: String, now: List<Int>) {
        val picked = now.toMutableSet(); var shown = roster; val dp = resources.displayMetrics.density; val side = (20 * dp).toInt()
        val list = ListView(this).apply { choiceMode = ListView.CHOICE_MODE_MULTIPLE; isVerticalScrollBarEnabled = true }
        fun fill() { list.adapter = ArrayAdapter(this, android.R.layout.simple_list_item_multiple_choice, shown.map { it.second }); for ((i, r) in shown.withIndex()) list.setItemChecked(i, r.first in picked) }
        list.setOnItemClickListener { _, _, i, _ -> val r = shown[i].first; if (list.isItemChecked(i)) picked.add(r) else picked.remove(r) }
        val plain = { s: String -> java.text.Normalizer.normalize(s, java.text.Normalizer.Form.NFD).filter { it.isLetterOrDigit() || it == ' ' }.lowercase() }
        val search = EditText(this).apply { hint = "Search, such as Steven or Great Ball"; inputType = android.text.InputType.TYPE_CLASS_TEXT or android.text.InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS; isSingleLine = true
            addTextChangedListener(object : android.text.TextWatcher { override fun beforeTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}; override fun onTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}; override fun afterTextChanged(s: android.text.Editable?) { val q = plain(s.toString().trim()); shown = roster.filter { q in plain(it.second) }; fill() } }) }
        // What is chosen already comes first.
        shown = roster.sortedBy { it.first !in picked }; fill()
        val box = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; addView(search, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply { setMargins(side, 0, side, 0) }); addView(list, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f)) }
        AlertDialog.Builder(this).setTitle("What is ${file.substringAfterLast('/')}?").setView(box).setPositiveButton("Done") { _, _ -> person("choose") { put("id", id); put("who", JSONArray(picked.toList())) } }.setNeutralButton("Nothing") { _, _ -> person("choose") { put("id", id); put("who", JSONArray()) } }.setNegativeButton("Cancel", null).show()
    }
    private fun askDrop(id: String, name: String) { AlertDialog.Builder(this).setTitle(name).setMessage("Take your model out and use the one that comes with the graphics?").setPositiveButton("Take out") { _, _ -> person("remove") { put("id", id) } }.setNegativeButton("Keep", null).show() }
    private val shapes = setOf("pmx", "smd", "glb", "gltf", "obj"); private val paints = setOf("png", "jpg", "jpeg", "bmp", "tga", "webp", "mtl", "bin")
    /** Copies models and their pictures into the app. Archives are opened, each into a folder with its own name. */
    private fun welcome(picked: List<Uri>, tree: Boolean) {
        people.copying(0, 0)
        thread {
            val r = runCatching {
                arrivals.deleteRecursively(); arrivals.mkdirs(); val found = ArrayList<Pair<Uri, String>>(); val wanted = shapes + paints + "zip"
                if (tree) walk(picked[0], DocumentsContract.getTreeDocumentId(picked[0]), "", found, 0, wanted) else for (u in picked) found.add(u to (nameOf(u) ?: "model.glb"))
                val good = found.filter { ending(it.second) in wanted }
                require(good.any { ending(it.second) in shapes + "zip" }) { if (found.any { ending(it.second) in setOf("rar", "7z") }) "Reverie opens .zip archives. Unpack .rar and .7z files first, for example in My Files, and choose the folder." else "There are no .pmx, .smd, .obj, .glb or .gltf models in what you chose. Other formats, such as .fbx, .dae or .mdl, can be turned into .glb with Blender." }
                var room = 3L shl 30
                for ((i, f) in good.withIndex()) {
                    runOnUiThread { people.copying(i, good.size) }; val to = File(arrivals, clean(f.second)); to.parentFile?.mkdirs()
                    contentResolver.openInputStream(f.first)!!.use { a -> to.outputStream().use { b -> room = pour(a, b, room) } }
                    if (ending(f.second) == "zip") { room = open(to, File(to.path.dropLast(4)), shapes + paints, room); to.delete() }
                }
            }
            runOnUiThread { r.onSuccess { people.copied(); person("scan") { put("paths", JSONArray().put(arrivals.path)) } }.onFailure { arrivals.deleteRecursively(); people.fail(it.message ?: "Couldn’t read those files.") } }
        }
    }
    private fun ending(n: String) = n.substringAfterLast('.', "").lowercase()
    private fun clean(n: String) = n.replace('\\', '/').split('/').filter { it.isNotBlank() && it != "." && it != ".." }.joinToString("/") { it.replace(Regex("""[\p{Cntrl}:]"""), "_") }.ifEmpty { "model" }
    private fun pour(a: java.io.InputStream, b: java.io.OutputStream, room: Long): Long { var left = room; val buffer = ByteArray(1 shl 18); while (true) { val n = a.read(buffer); if (n < 0) return left; left -= n; require(left > 0) { "These models take more than 3 GB. Choose fewer at a time." }; b.write(buffer, 0, n) } }
    /** Older archives hold Japanese names in an encoding of their own. */
    private fun open(zip: File, into: File, wanted: Set<String>, room: Long): Long {
        fun all(set: java.nio.charset.Charset): Long { var left = room; var count = 0
            java.util.zip.ZipFile(zip, set).use { z -> for (e in z.entries()) { if (e.isDirectory || ending(e.name) !in wanted) continue; require(++count < 20_000) { "This archive holds too many files." }
                val to = File(into, clean(e.name)); require(to.canonicalPath.startsWith(into.canonicalPath + File.separator)) { "This archive is damaged." }; to.parentFile?.mkdirs(); z.getInputStream(e).use { a -> to.outputStream().use { b -> left = pour(a, b, left) } } } }; return left }
        return try { all(Charsets.UTF_8) } catch (e: java.util.zip.ZipException) { if (e.message?.contains("encod", true) == true || e.message?.contains("name", true) == true) { into.deleteRecursively(); all(java.nio.charset.Charset.forName("Shift_JIS")) } else throw IllegalArgumentException("${zip.name} can’t be opened. It may be damaged or locked with a password.") } catch (e: IllegalArgumentException) { if (e.message?.contains("malformed", true) != true) throw e; into.deleteRecursively(); all(java.nio.charset.Charset.forName("Shift_JIS")) }
    }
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
                if (tree) walk(picked[0], DocumentsContract.getTreeDocumentId(picked[0]), "", found, 0, setOf("glb")) else for (u in picked) found.add(u to (nameOf(u) ?: "model.glb"))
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
    private fun walk(tree: Uri, id: String, at: String, out: ArrayList<Pair<Uri, String>>, depth: Int, wanted: Set<String>) {
        if (depth > 12 || out.size > 20_000) return
        contentResolver.query(DocumentsContract.buildChildDocumentsUriUsingTree(tree, id), arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID, DocumentsContract.Document.COLUMN_DISPLAY_NAME, DocumentsContract.Document.COLUMN_MIME_TYPE), null, null, null)?.use { c ->
            while (c.moveToNext()) { val child = c.getString(0); val name = c.getString(1) ?: continue
                if (c.getString(2) == DocumentsContract.Document.MIME_TYPE_DIR) walk(tree, child, "$at$name/", out, depth + 1, wanted) else if (ending(name) in wanted) out.add(DocumentsContract.buildDocumentUriUsingTree(tree, child) to at + name) }
        }
    }
    private fun nameOf(u: Uri) = contentResolver.query(u, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { if (it.moveToFirst()) it.getString(0) else null }
    private fun awake(on: Boolean) { if (on) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) }
    private fun hideBars() = window.insetsController?.run { systemBarsBehavior = WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE; hide(WindowInsets.Type.systemBars()) }
    private fun pick() = startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"), 1)
    override fun onActivityResult(request: Int, result: Int, data: Intent?) {
        super.onActivityResult(request, result, data)
        if (result == RESULT_OK && request == 2) { val many = data?.clipData; bring(if (many != null) List(many.itemCount) { many.getItemAt(it).uri } else listOfNotNull(data?.data).ifEmpty { return }, false); return }
        if (result == RESULT_OK && request == 4) { val many = data?.clipData; welcome(if (many != null) List(many.itemCount) { many.getItemAt(it).uri } else listOfNotNull(data?.data).ifEmpty { return }, false); return }
        if (result == RESULT_OK && request == 5) { welcome(listOf(data?.data ?: return), true); return }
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
    /** How large people are in the field, against the game's own size. */
    private val sizes = listOf("as in the original" to 1.0, "larger" to 1.4, "very large" to 1.75)
    private var size: Int get() = settings.getInt("size", 1).coerceIn(sizes.indices); set(v) { settings.edit().putInt("size", v).apply() }
    private fun stature() { ask("size") { put("scale", sizes[size].second) }; home.size(sizes[size].first) }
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
