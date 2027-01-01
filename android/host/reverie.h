// The door between the Android app and the game. Everything here is called on the app's main thread, except sound.
#pragma once
#include <stdbool.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
/// Folders for the player's files and for what came with the app. Returns what went wrong, or NULL.
const char *reverie_start(const char *support, const char *assets, const char *version, bool validate);
/// A new window, its size in pixels and the pixels per point. NULL when the window goes away.
void reverie_window(void *native, int width, int height, float density);
/// What the system covers on each side, and the fold (all zero without one), in pixels.
void reverie_insets(float left, float top, float right, float bottom, float foldLeft, float foldTop, float foldRight, float foldBottom);
/// One refresh. Times are seconds on the monotonic clock. Returns whether anything was drawn.
bool reverie_frame(double now, double next, double rate);
/// phase: 0 down, 1 move, 2 up, 3 cancelled. Pixels.
void reverie_touch(int finger, int phase, float x, float y, double time);
/// Buttons held on a controller, as the handheld's own bits, and its stick.
void reverie_pad(int keys, float x, float y);
void reverie_active(bool active);
/// 48 kHz, two channels, any thread.
void reverie_sound(float *interleaved, int frames);
/// What happened since the last call, as a JSON list, or NULL. Valid until the next call.
const char *reverie_events(void);
/// A request as JSON: {"do":"status"}, "import", "download", "cancel", "play", "leave", "choose".
void reverie_ask(const char *json);
#ifdef __cplusplus
}
#endif
