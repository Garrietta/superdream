// The app has no screen for importing models yet, so the decoder for compressed ones is left out.
#include "DracoBridge.h"
int32_t personalDracoDecode(const uint8_t *data, int32_t length, int32_t vertexCount, int32_t indexCount, const int32_t *attributeIDs, float *vertices, uint32_t *indices) {
    (void)data; (void)length; (void)vertexCount; (void)indexCount; (void)attributeIDs; (void)vertices; (void)indices;
    return 0;
}
