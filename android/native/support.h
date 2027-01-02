// Small system calls Swift cannot make itself.
#pragma once
#define _GNU_SOURCE
#include <fcntl.h>
#include <stdio.h>
#include <sys/syscall.h>
#include <unistd.h>
/// Notes on a file, by name. Written out here because the system's header for them upsets the compiler's view of others.
static inline long reverie_note_read(const char *path, const char *name, void *value, size_t size) { extern ssize_t getxattr(const char *, const char *, void *, size_t); return (long)getxattr(path, name, value, size); }
static inline int reverie_note_write(const char *path, const char *name, const void *value, size_t size) { extern int setxattr(const char *, const char *, const void *, size_t, int); return setxattr(path, name, value, size, 0); }
#if defined(__ANDROID__)
/// Connects Java to android/host/bridge.cpp. Returns what JNI_OnLoad should.
int reverie_bridge(void *_Nonnull vm);
#endif
/// Renames without replacing when flags is 1. Apps on Android may not make hard links, so this has to be one call.
static inline int reverie_renameat(int from, const char *_Nonnull a, int to, const char *_Nonnull b, unsigned flags) {
    return (int)syscall(SYS_renameat2, from, a, to, b, flags);
}
