package io.github.garrietta.reverie

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.content.res.ColorStateList
import android.view.Gravity
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.WindowInsets
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.ScrollView
import android.widget.TextView

/** The one screen around the game: add the cartridge, get the graphics, play. */
@SuppressLint("ViewConstructor")
class HomeView(c: Context, pick: () -> Unit, get: () -> Unit, stop: () -> Unit, begin: () -> Unit, share: () -> Unit, pace: () -> Unit, camera: () -> Unit, size: () -> Unit, models: () -> Unit, people: () -> Unit, light: () -> Unit) : ScrollView(c) {
    private val dp = resources.displayMetrics.density
    private val mint = Color.rgb(139, 232, 208); private val pale = Color.rgb(201, 192, 224); private val coral = Color.rgb(255, 160, 140)
    private val title = label("Reverie", 34f, Color.WHITE, true)
    private val lead = label("Pokémon Emerald in 3D, from your own cartridge file.", 16f, pale)
    private val rom = Step("Your game", "Choose your own Pokémon Emerald .gba file. It stays on this phone.", "Choose file", pick)
    private val art = Step("3D graphics", "A 694 MB download that takes 768 MB once installed. Wi-Fi is best.", "Download", get)
    private val bar = ProgressBar(c, null, android.R.attr.progressBarStyleHorizontal).apply { max = 1000; visibility = GONE; progressTintList = ColorStateList.valueOf(mint) }
    private val cancel = button("Stop", false, stop).apply { visibility = GONE }
    private val play = button("Play", true, begin).apply { isEnabled = false; alpha = 0.35f }
    private val news = label("", 15f, pale).apply { accessibilityLiveRegion = ACCESSIBILITY_LIVE_REGION_POLITE }
    private val about = label("An unofficial Android port of superdream by Anshu Chimala. Not made or supported by the original project. The Emerald enhancement may only be used noncommercially. 3D graphics © 2026 Anshu Chimala and contributors, CC BY-NC 4.0.", 12f, Color.argb(150, 201, 192, 224))
    private val log = button("Share log", false, share)
    private val motion = button("", false, pace)
    private val lens = button("", false, camera)
    private val tall = button("", false, size)
    private val own = button("Use your own Pokémon models", false, models).apply { visibility = GONE }
    private val cast = button("Use your own character and item models", false, people).apply { visibility = GONE }
    private val sun = button("Light check", false, light).apply { visibility = GONE }
    private var ready = false

    private inner class Step(name: String, text: String, action: String, run: () -> Unit) : LinearLayout(context) {
        val detail = label(text, 14f, pale); val go = button(action, false, run); val done = label("Ready", 15f, mint, true).apply { visibility = GONE }
        init {
            orientation = HORIZONTAL; gravity = Gravity.CENTER_VERTICAL; background = GradientDrawable().apply { cornerRadius = 20 * dp; setColor(Color.argb(26, 255, 255, 255)) }; val p = (16 * dp).toInt(); setPadding(p, p, p, p)
            addView(LinearLayout(context).apply { orientation = VERTICAL; addView(label(name, 18f, Color.WHITE, true)); addView(detail) }, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f).apply { marginEnd = (12 * dp).toInt() }); addView(go); addView(done)
        }
        fun set(ok: Boolean, can: Boolean) { done.visibility = if (ok) VISIBLE else GONE; go.visibility = if (ok) GONE else VISIBLE; go.isEnabled = can; go.alpha = if (can) 1f else 0.35f }
    }

    init {
        setBackgroundColor(Color.rgb(19, 14, 32)); isFillViewport = true
        val column = LinearLayout(c).apply { orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER_VERTICAL }
        for ((v, gap) in listOf(title to 0, lead to 2, rom to 26, art to 12, bar to 14, cancel to 4, play to 22, own to 12, cast to 10, motion to 10, lens to 10, tall to 10, news to 14, about to 28, sun to 10, log to 4))
            column.addView(v, LinearLayout.LayoutParams(if (v === log || v === cancel || v === sun) WRAP_CONTENT else MATCH_PARENT, WRAP_CONTENT).apply { topMargin = (gap * dp).toInt() })
        addView(column, FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT, Gravity.CENTER_HORIZONTAL))
        setOnApplyWindowInsetsListener { _, i -> val s = i.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout()); pad(s.left, s.top, s.right, s.bottom); i }
        rom.set(false, false); art.set(false, false)
    }
    private var edges = IntArray(4)
    private fun pad(l: Int, t: Int, r: Int, b: Int) { edges = intArrayOf(l, t, r, b); val side = maxOf((24 * dp).toInt(), ((width - 560 * dp) / 2).toInt()); setPadding(l + side, t + (24 * dp).toInt(), r + side, b + (24 * dp).toInt()) }
    override fun onSizeChanged(w: Int, h: Int, ow: Int, oh: Int) { super.onSizeChanged(w, h, ow, oh); post { pad(edges[0], edges[1], edges[2], edges[3]) } }

    private fun label(s: String, size: Float, color: Int, bold: Boolean = false) = TextView(context).apply { text = s; textSize = size; setTextColor(color); if (bold) typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL) }
    private fun button(s: String, strong: Boolean, run: () -> Unit) = Button(context).apply {
        text = s; isAllCaps = false; textSize = if (strong) 19f else 15f; setTextColor(if (strong) Color.rgb(19, 14, 32) else mint); stateListAnimator = null; minHeight = ((if (strong) 58 else 48) * dp).toInt(); val p = (20 * dp).toInt(); setPadding(p, 0, p, 0)
        background = RippleDrawable(ColorStateList.valueOf(Color.argb(60, 255, 255, 255)), GradientDrawable().apply { cornerRadius = 29 * dp; setColor(if (strong) mint else Color.argb(30, 139, 232, 208)) }, null); setOnClickListener { run() }
    }

    fun pace(smooth: Boolean) { motion.text = if (smooth) "Picture: up to 120 fps and full sharpness. Warmer, uses more battery" else "Picture: 60 fps, cooler phone" }
    fun camera(calm: Boolean) { lens.text = if (calm) "Battle camera: calm" else "Battle camera: lively, as in the original" }
    fun size(name: String) { tall.text = "People outdoors: $name" }
    fun say(s: String) { news.setTextColor(pale); news.text = s }
    fun note(s: String) = say(s)
    fun fail(s: String) { news.setTextColor(coral); news.text = s }
    fun status(hasRom: Boolean, hasArt: Boolean, busy: Boolean, checking: Boolean) {
        rom.set(hasRom, true); art.set(hasArt, !busy); ready = hasRom && hasArt; play.isEnabled = ready; play.alpha = if (ready) 1f else 0.35f; own.visibility = if (ready) VISIBLE else GONE; sun.visibility = own.visibility; cast.visibility = own.visibility
        val loading = busy && !checking; bar.visibility = if (loading) VISIBLE else GONE; cancel.visibility = bar.visibility; if (!loading) bar.progress = 0
        if (checking) say("Checking the installed graphics…") else if (!busy && news.text.endsWith("…")) say("")
    }
    fun progress(done: Long, all: Long) { bar.progress = (done * 1000 / maxOf(1, all)).toInt(); say(if (done >= all) "Installing…" else "${done / 1_000_000} of ${all / 1_000_000} MB") }
}
