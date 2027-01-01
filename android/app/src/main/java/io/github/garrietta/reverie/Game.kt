package io.github.garrietta.reverie

import android.view.Surface

/** The Swift game. See android/host/reverie.h for what each call means. Main thread only. */
object Game {
    init { System.loadLibrary("Reverie") }
    @JvmStatic external fun start(support: String, assets: String, cache: String, certificates: String, log: String, version: String): String?
    @JvmStatic external fun window(surface: Surface?, width: Int, height: Int, density: Float)
    @JvmStatic external fun insets(l: Float, t: Float, r: Float, b: Float, foldL: Float, foldT: Float, foldR: Float, foldB: Float)
    @JvmStatic external fun frame(now: Double, next: Double, rate: Double): Boolean
    @JvmStatic external fun touch(finger: Int, phase: Int, x: Float, y: Float, time: Double)
    @JvmStatic external fun pad(keys: Int, x: Float, y: Float)
    @JvmStatic external fun active(on: Boolean)
    @JvmStatic external fun sound(on: Boolean)
    @JvmStatic external fun ask(json: String)
    @JvmStatic external fun events(): String?
}
