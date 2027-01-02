// Decodes PNG and JPEG with colors left exactly as stored, where the drawing library multiplies them by alpha.
#define STB_IMAGE_IMPLEMENTATION
#define STB_IMAGE_STATIC
#define STBI_ONLY_PNG
#define STBI_ONLY_JPEG
#define STBI_NO_STDIO
#pragma clang diagnostic ignored "-Wunused-function"
#include "plutovg-stb-image.h"
#include "vector_image.h"
unsigned char *reverie_image_decode(const void *data, size_t size, int *w, int *h, int *channels) { return stbi_load_from_memory(data, (int)size, w, h, channels, 4); }
void reverie_image_free(unsigned char *p) { stbi_image_free(p); }

#include "webp/decode.h"
bool reverie_webp_size(const void *data, size_t size, int *w, int *h) {
    WebPBitstreamFeatures f; if (WebPGetFeatures(data, size, &f) != VP8_STATUS_OK || f.has_animation) return false;
    *w = f.width; *h = f.height; return true;
}
bool reverie_webp_decode(const void *data, size_t size, unsigned char *pixels, int w, int h) {
    WebPDecoderConfig c; if (!WebPInitDecoderConfig(&c) || WebPGetFeatures(data, size, &c.input) != VP8_STATUS_OK || c.input.width != w || c.input.height != h || c.input.has_animation) return false;
    c.output.colorspace = MODE_rgbA; c.output.is_external_memory = 1; c.output.u.RGBA.rgba = pixels; c.output.u.RGBA.stride = w * 4; c.output.u.RGBA.size = (size_t)w * (size_t)h * 4;
    bool ok = WebPDecode(data, size, &c) == VP8_STATUS_OK; WebPFreeDecBuffer(&c.output); return ok;
}
