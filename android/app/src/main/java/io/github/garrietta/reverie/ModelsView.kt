package io.github.garrietta.reverie

import android.annotation.SuppressLint
import android.content.Context
import android.content.res.ColorStateList
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.text.TextUtils
import android.util.LruCache
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.WindowInsets
import android.widget.BaseAdapter
import android.widget.Button
import android.widget.CheckBox
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ListView
import android.widget.ProgressBar
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject

/** Puts the player's own 3D models into the game: choose files, check the matches, prepare, install. With `people` they are characters instead of creatures. */
@SuppressLint("ViewConstructor")
class ModelsView(c: Context, private val act: (String, JSONObject.() -> Unit) -> Unit, private val files: () -> Unit, private val folder: () -> Unit, private val link: () -> Unit, private val close: () -> Unit, private val people: Boolean = false, private val who: (String, String, List<Int>) -> Unit = { _, _, _ -> }, private val drop: (String, String) -> Unit = { _, _ -> }) : LinearLayout(c) {
    private val dp = resources.displayMetrics.density
    private val mint = Color.rgb(139, 232, 208); private val pale = Color.rgb(201, 192, 224); private val coral = Color.rgb(255, 160, 140); private val night = Color.rgb(19, 14, 32)
    private class Row(val id: String, val name: String, val note: String, val on: Boolean, val can: Boolean, val warn: Boolean, val face: String, val who: List<Int>)
    private var rows = listOf<Row>(); private var stage = "closed"; private var copying = false
    private val faces = object : LruCache<String, android.graphics.Bitmap>(8 shl 20) { override fun sizeOf(k: String, b: android.graphics.Bitmap) = b.byteCount }

    private val heading = if (people) "Your own characters and items" else "Your own models"
    private val title = label(heading, 26f, Color.WHITE, true)
    private val text = label("", 15f, pale)
    private val bar = ProgressBar(c, null, android.R.attr.progressBarStyleHorizontal).apply { max = 1000; progressTintList = ColorStateList.valueOf(mint); indeterminateTintList = ColorStateList.valueOf(mint) }
    private val news = label("", 15f, coral).apply { accessibilityLiveRegion = ACCESSIBILITY_LIVE_REGION_POLITE }
    private val sources = LinearLayout(c).apply { orientation = VERTICAL }
    private val again = button("", false) { act("resume") {} }; private val forget = button("Forget the last import", false) { act("discard") {} }; private val remove = button("", false) { act("remove") {} }
    private val some = LinearLayout(c).apply { orientation = HORIZONTAL }
    private val all = button("All", false) { act(if (stage == "matches") "all" else "keepAll") { put("on", true); put("moving", false) } }
    private val none = button("None", false) { act(if (stage == "matches") "all" else "keepAll") { put("on", false); put("moving", true) } }
    private val list = ListView(c).apply { divider = null; adapter = Shelf(); setSelector(android.R.color.transparent); setOnItemClickListener { _, _, i, _ -> rows.getOrNull(i)?.takeIf { it.can }?.let { r -> if (!people) act("toggle") { put("id", r.id); put("on", !r.on) } else if (stage == "source") drop(r.id, r.name) else if (stage == "matches") who(r.id, r.note, r.who) } } }
    private val go = button("", true) { if (stage == "installed") close() else act(if (stage == "matches") "convert" else "finish") {} }
    private val back = button("Back", false) { back() }

    init {
        orientation = VERTICAL; setBackgroundColor(night); isClickable = true
        for (b in listOfNotNull(button(if (people) "Choose .zip or model files" else "Choose .glb files or a .zip", false, files), button("Choose a folder", false, folder), if (people) null else button("Use a public GitHub link", false, link), again, forget, remove)) sources.addView(b, LayoutParams(MATCH_PARENT, WRAP_CONTENT).apply { topMargin = (10 * dp).toInt() })
        some.addView(all, LayoutParams(0, WRAP_CONTENT, 1f).apply { marginEnd = (5 * dp).toInt() }); some.addView(none, LayoutParams(0, WRAP_CONTENT, 1f).apply { marginStart = (5 * dp).toInt() })
        fun add(v: View, gap: Int, weight: Float = 0f) = addView(v, LayoutParams(MATCH_PARENT, if (weight > 0) 0 else WRAP_CONTENT, weight).apply { topMargin = (gap * dp).toInt() })
        add(title, 0); add(text, 6); add(bar, 10); add(news, 6); add(sources, 8); add(some, 10); add(list, 8, 1f); add(go, 10); add(back, 8)
        setOnApplyWindowInsetsListener { _, i -> val s = i.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout()); edges = intArrayOf(s.left, s.top, s.right, s.bottom); pad(); i }; show(JSONObject())
    }
    private var edges = IntArray(4)
    private fun pad() { val p = (20 * dp).toInt(); val side = maxOf(p, ((width - 640 * dp) / 2).toInt()); setPadding(edges[0] + side, edges[1] + p, edges[2] + side, edges[3] + p) }
    override fun onSizeChanged(w: Int, h: Int, ow: Int, oh: Int) { super.onSizeChanged(w, h, ow, oh); post { pad() } }

    private fun label(s: String, size: Float, color: Int, bold: Boolean = false) = TextView(context).apply { text = s; textSize = size; setTextColor(color); if (bold) typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL) }
    private fun button(s: String, strong: Boolean, run: () -> Unit) = Button(context).apply {
        text = s; isAllCaps = false; textSize = if (strong) 18f else 15f; setTextColor(if (strong) night else mint); stateListAnimator = null; minHeight = ((if (strong) 56 else 48) * dp).toInt(); val p = (16 * dp).toInt(); setPadding(p, 0, p, 0)
        background = RippleDrawable(ColorStateList.valueOf(Color.argb(60, 255, 255, 255)), GradientDrawable().apply { cornerRadius = 28 * dp; setColor(if (strong) mint else Color.argb(30, 139, 232, 208)) }, null); setOnClickListener { run() }
    }
    private fun View.shown(on: Boolean) { visibility = if (on) VISIBLE else GONE }

    /** Files are on their way from the phone's storage into the app. */
    fun copying(done: Int, all: Int) { copying = true; title.text = heading; text.text = if (all > 0) "Copying $done of $all" else "Copying the files"; news.text = ""; bar.shown(true); bar.isIndeterminate = all <= 0; bar.progress = if (all > 0) done * 1000 / all else 0; for (v in listOf(sources, some, list, go)) v.shown(false) }
    fun copied() { copying = false; show(last) }
    fun fail(s: String) { copying = false; show(last); news.text = s }
    private var last = JSONObject()
    fun show(e: JSONObject) {
        last = e; e.optJSONArray("rows")?.let { rows = read(it); (list.adapter as BaseAdapter).notifyDataSetChanged() }; if (copying) return
        val was = stage; stage = e.optString("stage", "closed"); if (was != stage && e.optJSONArray("rows") == null && !people && stage !in listOf("matches", "motion", "archive")) { rows = listOf(); (list.adapter as BaseAdapter).notifyDataSetChanged() }
        val busy = e.optString("busy"); val chosen = e.optInt("chosen"); val count = e.optInt("files"); val mine = e.optInt("mine"); val saved = e.optInt("saved"); val working = busy.isNotEmpty()
        text.text = when {
            working -> busy + (e.optString("detail").takeIf { it.isNotEmpty() && stage != "source" }?.let { ": $it" } ?: "") + (if (stage == "motion") "\nKeep Reverie open and on screen. If it stops, you can go on from here later." else "")
            people && stage == "matches" -> (if (count == 1) "One model found." else "$count models found.") + " $chosen of the game’s people and things get one. Tap a model to say what it is."
            people && stage == "installed" -> (if (chosen == 1) "One model is ready." else "$chosen models are ready.") + (if (e.optInt("failed") > 0) " ${e.optInt("failed")} didn’t work." else "") + " You’ll see them the next time you play."
            people && stage == "source" -> "Put your own 3D models in place of the game’s people and things: trainers, Poké Balls, berries, boulders. Reverie reads .pmx, .smd, .obj, .glb and .gltf. Keep the pictures with the model: pick the .zip as you got it, or its folder. The app goes by the names of files and folders, such as Steven, Hiker, Poké Ball or Great Ball, and you can correct it. People walk, ride and throw by themselves, and balls open. Use models you made or may use. They stay on this phone." + (if (mine > 0) "\n\nIn use now. Tap one to take it out." else "")
            stage == "matches" -> "$chosen of $count files chosen." + (if (e.optInt("unmatched") > 0) " ${e.optInt("unmatched")} have a name the app can’t match." else "") + (if (e.optInt("conflicts") > 0) " ${e.optInt("conflicts")} compete for the same place. Tap the one you want." else "")
            stage == "motion" || stage == "archive" -> "$chosen ready to install." + (if (e.optInt("failed") > 0) " ${e.optInt("failed")} didn’t work." else "") + " Most move with the game’s general animations. A few stand still."
            stage == "installed" -> "Your models are installed. You’ll see them the next time you play."
            stage == "closed" -> ""
            else -> "The free graphics come with stand-in creatures. Here you can put your own 3D models in their place. Name each file by its number in the National Pokédex or by its name: 258.glb, mudkip.glb, 258-shiny.glb. Use models you made or may use. They stay on this phone. People can’t be replaced yet."
        }
        keepScreenOn = working; bar.shown(working); val done = e.optDouble("done", -1.0); bar.isIndeterminate = done < 0; if (done >= 0) bar.progress = (done * 1000).toInt(); news.text = e.optString("trouble")
        sources.shown(stage == "source" && !working); again.shown(saved > 0); again.text = "Continue the last import, $saved models"; forget.shown(saved > 0); remove.shown(mine > 0); remove.text = if (people) "Remove all $mine" else "Remove my $mine models"
        val listed = stage in listOf("matches", "motion", "archive"); list.shown(listed || people && (stage == "installed" || stage == "source" && mine > 0 && !working)); some.shown(listed && !working); all.text = if (stage == "matches") "All matches" else "All of them"; none.text = if (stage == "matches") "None" else "Only those that move"
        go.shown(listed && !working || stage == "installed"); go.isEnabled = stage == "installed" || chosen > 0; go.alpha = if (go.isEnabled) 1f else 0.35f; go.text = when (stage) { "matches" -> if (people) (if (chosen == 1) "Use this model" else "Use these $chosen models") else "Prepare $chosen models"; "installed" -> "Done"; else -> "Install $chosen models" }
        back.shown(stage != "installed"); back.text = if (working) (if (yes(e, "stopping")) "Stopping…" else "Stop") else if (listed) "Back" else "Close"
    }
    fun back() { if (copying) return; val working = last.optString("busy").isNotEmpty(); when { working -> act("cancel") {}; stage in listOf("matches", "motion", "archive") -> act("back") {}; else -> close() } }
    private fun yes(o: JSONObject, k: String): Boolean = when (val v = o.opt(k)) { is Boolean -> v; is Number -> v.toInt() != 0; else -> false }
    private fun read(a: JSONArray): List<Row> = List(a.length()) { i -> val o = a.getJSONObject(i); Row(o.getString("id"), o.getString("name"), o.getString("note"), yes(o, "on"), yes(o, "can"), yes(o, "warn"), o.optString("face"), o.optJSONArray("who")?.let { w -> List(w.length()) { w.getInt(it) } } ?: listOf()) }

    private inner class Line : LinearLayout(context) {
        val box = CheckBox(context).apply { isClickable = false; isFocusable = false; buttonTintList = ColorStateList.valueOf(mint) }; val face = ImageView(context); val name = label("", 16f, Color.WHITE, true); val note = label("", 13f, pale).apply { maxLines = 2; ellipsize = TextUtils.TruncateAt.MIDDLE }
        init {
            orientation = HORIZONTAL; gravity = Gravity.CENTER_VERTICAL; minimumHeight = (60 * dp).toInt(); val s = ((if (people) 60 else 46) * dp).toInt(); addView(box); addView(face, LayoutParams(s, if (people) s * 4 / 3 else s).apply { marginEnd = (10 * dp).toInt() })
            addView(LinearLayout(context).apply { orientation = VERTICAL; addView(name); addView(note) }, LayoutParams(0, WRAP_CONTENT, 1f))
        }
    }
    private inner class Shelf : BaseAdapter() {
        override fun getCount() = rows.size
        override fun getItem(i: Int) = rows[i]
        override fun getItemId(i: Int) = i.toLong()
        override fun getView(i: Int, old: View?, parent: ViewGroup?): View {
            val v = old as? Line ?: Line(); val r = rows[i]; v.name.text = r.name; v.note.text = r.note; v.note.setTextColor(if (r.warn) coral else pale); v.box.isChecked = r.on; v.box.visibility = if (people && stage != "matches") GONE else if (r.can) VISIBLE else INVISIBLE; v.alpha = if (r.can || r.warn || stage == "installed") 1f else 0.6f
            v.face.shown(r.face.isNotEmpty()); if (r.face.isNotEmpty()) v.face.setImageBitmap(faces.get(r.face) ?: BitmapFactory.decodeFile(r.face, BitmapFactory.Options().apply { inSampleSize = if (people) 1 else 4 })?.also { faces.put(r.face, it) }); return v
        }
    }
}
