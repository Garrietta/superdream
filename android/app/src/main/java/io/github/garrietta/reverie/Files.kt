package io.github.garrietta.reverie

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.content.Context
import java.io.File
import java.security.KeyStore
import java.util.Base64
import javax.net.ssl.TrustManagerFactory
import javax.net.ssl.X509TrustManager

/** Puts what came with the app where the game can read it. Runs off the main thread. */
object Files {
    fun support(c: Context) = File(c.filesDir, "Library")
    fun log(c: Context) = File(c.filesDir, "log.txt")

    /** Everything worth sending when something goes wrong: this run, the one before, and why Android last ended the app. */
    fun report(c: Context): String {
        fun tail(f: File, n: Int) = if (f.exists()) f.readText().takeLast(n) else "(none)"
        return "This run:\n${tail(log(c), 40_000)}\n\nThe run before:\n${tail(File(log(c).path + ".1"), 30_000)}\n\n${runCatching { endings(c) }.getOrDefault("")}"
    }
    private fun endings(c: Context) = c.getSystemService(ActivityManager::class.java).getHistoricalProcessExitReasons(c.packageName, 0, 3).joinToString("\n\n") { e ->
        val names = mapOf(ApplicationExitInfo.REASON_CRASH to "crash", ApplicationExitInfo.REASON_CRASH_NATIVE to "native crash", ApplicationExitInfo.REASON_ANR to "not responding", ApplicationExitInfo.REASON_LOW_MEMORY to "low memory", ApplicationExitInfo.REASON_SIGNALED to "signal")
        "Ended ${java.util.Date(e.timestamp)}: ${names[e.reason] ?: "reason ${e.reason}"} ${e.status}, ${e.description ?: ""}, ${e.pss / 1024} MB\n" + when (e.reason) {
            ApplicationExitInfo.REASON_ANR -> e.traceInputStream?.use { it.readBytes().decodeToString() }?.substringAfter("\"main\"", "")?.take(6000) ?: ""
            // The report is a protocol buffer. The readable parts hold the signal and the names of the functions.
            ApplicationExitInfo.REASON_CRASH_NATIVE -> e.traceInputStream?.use { i -> Regex("[\\x20-\\x7e]{6,}").findAll(i.readBytes().toString(Charsets.ISO_8859_1)).map { it.value }.filter { "/apex/" !in it && "/system/" !in it }.take(140).joinToString("\n") } ?: ""
            else -> ""
        }
    }

    fun unpack(c: Context): File {
        val to = File(c.noBackupFilesDir, "assets"); val done = File(to, ".version"); val now = "${BuildConfig.VERSION_CODE}"
        if (done.exists() && done.readText() == now) return to
        to.deleteRecursively(); for (d in listOf("fonts", "Hardware", "licenses")) copy(c, d, File(to, d))
        file(c, "shaders.bin", File(to, "shaders.bin")); done.writeText(now); return to
    }
    private fun copy(c: Context, from: String, to: File) {
        val names = c.assets.list(from) ?: return
        if (names.isEmpty()) file(c, from, to) else { to.mkdirs(); for (n in names) copy(c, "$from/$n", File(to, n)) }
    }
    private fun file(c: Context, from: String, to: File) { to.parentFile?.mkdirs(); c.assets.open(from).use { i -> to.outputStream().use { i.copyTo(it, 1 shl 16) } } }

    /** The downloader wants the phone's trusted certificates as one file. */
    fun certificates(c: Context): File {
        val out = File(c.cacheDir, "certificates.pem"); val f = TrustManagerFactory.getInstance(TrustManagerFactory.getDefaultAlgorithm()); f.init(null as KeyStore?)
        val line = Base64.getMimeEncoder(64, "\n".toByteArray())
        out.writeText(f.trustManagers.filterIsInstance<X509TrustManager>().flatMap { it.acceptedIssuers.toList() }.joinToString("") { "-----BEGIN CERTIFICATE-----\n${line.encodeToString(it.encoded)}\n-----END CERTIFICATE-----\n" }); return out
    }
}
