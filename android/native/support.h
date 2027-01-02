// Small system calls Swift cannot make itself.
#pragma once
#define _GNU_SOURCE
#include <sys/xattr.h>
#include <fcntl.h>
#include <stdio.h>
#include <sys/syscall.h>
#include <unistd.h>
#if defined(__ANDROID__)
/// Connects Java to android/host/bridge.cpp. Returns what JNI_OnLoad should.
int reverie_bridge(void *_Nonnull vm);
#endif
/// Renames without replacing when flags is 1. Apps on Android may not make hard links, so this has to be one call.
static inline int reverie_renameat(int from, const char *_Nonnull a, int to, const char *_Nonnull b, unsigned flags) {
    return (int)syscall(SYS_renameat2, from, a, to, b, flags);
}
