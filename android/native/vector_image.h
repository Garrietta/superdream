#pragma once
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
/// Straight (not premultiplied) RGBA. Free with reverie_image_free.
unsigned char *reverie_image_decode(const void *data, size_t size, int *w, int *h, int *channels);
void reverie_image_free(unsigned char *p);
#ifdef __cplusplus
}
#endif
