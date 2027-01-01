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
