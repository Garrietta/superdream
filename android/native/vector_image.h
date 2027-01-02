#pragma once
#include <stdbool.h>
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
/// Straight (not premultiplied) RGBA. Free with reverie_image_free.
unsigned char *reverie_image_decode(const void *data, size_t size, int *w, int *h, int *channels);
/// A still WebP picture: its size, or false. Then its pixels into w * h * 4 bytes, red first, colours multiplied by alpha.
bool reverie_webp_size(const void *data, size_t size, int *w, int *h);
bool reverie_webp_decode(const void *data, size_t size, unsigned char *pixels, int w, int h);
void reverie_image_free(unsigned char *p);
#ifdef __cplusplus
}
#endif
