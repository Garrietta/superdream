#include "compression.h"
#include <brotli/decode.h>
#include <brotli/encode.h>
#include <lzfse.h>

size_t compression_decode_scratch_buffer_size(compression_algorithm a) { return a == COMPRESSION_LZFSE ? lzfse_decode_scratch_size() : 0; }
size_t compression_decode_buffer(uint8_t *dst, size_t room, const uint8_t *src, size_t size, void *scratch, compression_algorithm a) {
    if (a == COMPRESSION_LZFSE) return lzfse_decode_buffer(dst, room, src, size, scratch);
    size_t n = room;
    return BrotliDecoderDecompress(size, src, &n, dst) == BROTLI_DECODER_RESULT_SUCCESS ? n : 0;
}
size_t compression_encode_buffer(uint8_t *dst, size_t room, const uint8_t *src, size_t size, void *scratch, compression_algorithm a) {
    (void)scratch;
    if (a == COMPRESSION_LZFSE) return lzfse_encode_buffer(dst, room, src, size, NULL);
    size_t n = room;
    return BrotliEncoderCompress(2, BROTLI_DEFAULT_WINDOW, BROTLI_MODE_GENERIC, size, src, &n, dst) ? n : 0;
}
compression_status compression_stream_init(compression_stream *s, compression_stream_operation op, compression_algorithm a) {
    if (op != COMPRESSION_STREAM_DECODE || a != COMPRESSION_BROTLI) return COMPRESSION_STATUS_ERROR;
    s->state = BrotliDecoderCreateInstance(NULL, NULL, NULL);
    return s->state ? COMPRESSION_STATUS_OK : COMPRESSION_STATUS_ERROR;
}
compression_status compression_stream_process(compression_stream *s, int flags) {
    BrotliDecoderResult r = BrotliDecoderDecompressStream(s->state, &s->src_size, &s->src_ptr, &s->dst_size, &s->dst_ptr, NULL);
    if (r == BROTLI_DECODER_RESULT_SUCCESS) return COMPRESSION_STATUS_END;
    // Out of input or out of room is only a pause when more may follow.
    return r == BROTLI_DECODER_RESULT_ERROR || (flags & COMPRESSION_STREAM_FINALIZE) ? COMPRESSION_STATUS_ERROR : COMPRESSION_STATUS_OK;
}
compression_status compression_stream_destroy(compression_stream *s) { BrotliDecoderDestroyInstance(s->state); s->state = NULL; return COMPRESSION_STATUS_OK; }
