// Java on one side, the game's C door on the other, and the speaker.
#include <aaudio/AAudio.h>
#include <android/log.h>
#include <android/native_window_jni.h>
#include <jni.h>
#include <stdlib.h>
#include <unistd.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdio.h>
#include <string>
#include "reverie.h"
#define JAVA(type, name) static type JNICALL game_##name
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, "Reverie", __VA_ARGS__)

static std::string text(JNIEnv *e, jstring s) { const char *c = e->GetStringUTFChars(s, nullptr); std::string r(c); e->ReleaseStringUTFChars(s, c); return r; }

// Swift's print, NSLog and last words before a crash go to the standard streams, which Android throws away. Send them
// straight to a file that the player can share. Nothing in between can lose the end of it.
static void keepLog(const std::string &path) {
  rename(path.c_str(), (path + ".1").c_str()); int f = open(path.c_str(), O_WRONLY | O_CREAT | O_TRUNC | O_APPEND | O_CLOEXEC, 0600); if (f < 0) return;
  dup2(f, 1); dup2(f, 2); close(f); setvbuf(stdout, nullptr, _IOLBF, 0); setvbuf(stderr, nullptr, _IONBF, 0);
}

static AAudioStream *stream; static bool wanted;
static aaudio_data_callback_result_t fill(AAudioStream *, void *, void *data, int32_t frames) { reverie_sound((float *)data, frames); return AAUDIO_CALLBACK_RESULT_CONTINUE; }
static void openSound();
static void lost(AAudioStream *s, void *, aaudio_result_t) {   // Headphones came or went. A stream may not close itself here.
  pthread_t t; pthread_create(&t, nullptr, [](void *old) -> void * { AAudioStream_close((AAudioStream *)old); return nullptr; }, s); pthread_detach(t);
  if (stream == s) stream = nullptr;
  if (wanted) openSound();
}
static void openSound() {
  AAudioStreamBuilder *b; if (AAudio_createStreamBuilder(&b) != AAUDIO_OK) return;
  AAudioStreamBuilder_setFormat(b, AAUDIO_FORMAT_PCM_FLOAT); AAudioStreamBuilder_setChannelCount(b, 2); AAudioStreamBuilder_setSampleRate(b, 48000);
  AAudioStreamBuilder_setPerformanceMode(b, AAUDIO_PERFORMANCE_MODE_LOW_LATENCY); AAudioStreamBuilder_setUsage(b, AAUDIO_USAGE_GAME);
  AAudioStreamBuilder_setDataCallback(b, fill, nullptr); AAudioStreamBuilder_setErrorCallback(b, lost, nullptr);
  aaudio_result_t r = AAudioStreamBuilder_openStream(b, &stream); AAudioStreamBuilder_delete(b);
  if (r != AAUDIO_OK) { LOGE("Sound: %s", AAudio_convertResultToText(r)); stream = nullptr; return; }
  AAudioStream_setBufferSizeInFrames(stream, 3 * AAudioStream_getFramesPerBurst(stream)); AAudioStream_requestStart(stream);
}

JAVA(jstring, start)(JNIEnv *e, jclass, jstring support, jstring assets, jstring cache, jstring certificates, jstring log, jstring version) {
  std::string s = text(e, support), a = text(e, assets), c = text(e, cache);
  setenv("HOME", s.c_str(), 1); setenv("CFFIXED_USER_HOME", s.c_str(), 1); setenv("TMPDIR", c.c_str(), 1); setenv("URLSessionCertificateAuthorityInfoFile", text(e, certificates).c_str(), 1);
  keepLog(text(e, log));
  const char *bad = reverie_start(s.c_str(), a.c_str(), text(e, version).c_str(), false); return bad ? e->NewStringUTF(bad) : nullptr;
}
static ANativeWindow *window;
JAVA(void, window)(JNIEnv *e, jclass, jobject surface, jint w, jint h, jfloat density) {
  ANativeWindow *n = surface ? ANativeWindow_fromSurface(e, surface) : nullptr; reverie_window(n, w, h, density);
  if (window) ANativeWindow_release(window);
  window = n;
}
JAVA(void, insets)(JNIEnv *, jclass, jfloat l, jfloat t, jfloat r, jfloat b, jfloat fl, jfloat ft, jfloat fr, jfloat fb) { reverie_insets(l, t, r, b, fl, ft, fr, fb); }
JAVA(jboolean, frame)(JNIEnv *, jclass, jdouble now, jdouble next, jdouble rate) { return reverie_frame(now, next, rate); }
JAVA(void, touch)(JNIEnv *, jclass, jint id, jint phase, jfloat x, jfloat y, jdouble time) { reverie_touch(id, phase, x, y, time); }
JAVA(void, pad)(JNIEnv *, jclass, jint keys, jfloat x, jfloat y) { reverie_pad(keys, x, y); }
JAVA(void, active)(JNIEnv *, jclass, jboolean on) { reverie_active(on); }
JAVA(void, ask)(JNIEnv *e, jclass, jstring json) { reverie_ask(text(e, json).c_str()); }
JAVA(jstring, events)(JNIEnv *e, jclass) { const char *s = reverie_events(); return s ? e->NewStringUTF(s) : nullptr; }
JAVA(void, sound)(JNIEnv *, jclass, jboolean on) {
  wanted = on; if (on && !stream) openSound(); else if (!on && stream) { AAudioStream *s = stream; stream = nullptr; AAudioStream_requestStop(s); AAudioStream_close(s); }
}

// Tells Java where each function is. Looking them up by name would need the linker to offer them, and the Swift driver
// hides everything that comes from a library like this one.
static const JNINativeMethod table[] = {
  {"start", "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;", (void *)game_start},
  {"window", "(Landroid/view/Surface;IIF)V", (void *)game_window},
  {"insets", "(FFFFFFFF)V", (void *)game_insets},
  {"frame", "(DDD)Z", (void *)game_frame},
  {"touch", "(IIFFD)V", (void *)game_touch},
  {"pad", "(IFF)V", (void *)game_pad},
  {"active", "(Z)V", (void *)game_active},
  {"ask", "(Ljava/lang/String;)V", (void *)game_ask},
  {"events", "()Ljava/lang/String;", (void *)game_events},
  {"sound", "(Z)V", (void *)game_sound},
};
extern "C" int reverie_bridge(void *vm) {
  JNIEnv *e; if (((JavaVM *)vm)->GetEnv((void **)&e, JNI_VERSION_1_6) != JNI_OK) return JNI_ERR;
  jclass c = e->FindClass("io/github/garrietta/reverie/Game"); if (!c) return JNI_ERR;
  return e->RegisterNatives(c, table, sizeof table / sizeof *table) == JNI_OK ? JNI_VERSION_1_6 : JNI_ERR;
}
