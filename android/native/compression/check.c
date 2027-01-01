#include "compression.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
int main(void) {
    enum { N = 300000 }; static uint8_t a[N], b[N + 65536], c[N + 1]; for (int i = 0; i < N; i++) a[i] = (uint8_t)(i * i >> 7 & 31);
    compression_algorithm k[2] = {COMPRESSION_LZFSE, COMPRESSION_BROTLI};
    for (int i = 0; i < 2; i++) { size_t n = compression_encode_buffer(b, sizeof b, a, N, NULL, k[i]), m = compression_decode_buffer(c, N + 1, b, n, NULL, k[i]); if (!n || n > N / 2 || m != N || memcmp(a, c, N)) { printf("compression %d failed: %zu %zu\n", i, n, m); return 1; } }
    size_t n = compression_encode_buffer(b, sizeof b, a, N, NULL, COMPRESSION_BROTLI);
    compression_stream s = {c, N + 1, b, n, NULL}; compression_stream_init(&s, COMPRESSION_STREAM_DECODE, COMPRESSION_BROTLI);
    s.dst_ptr = c; s.dst_size = N + 1; s.src_ptr = b; s.src_size = n; int r = compression_stream_process(&s, COMPRESSION_STREAM_FINALIZE); compression_stream_destroy(&s);
    if (r != COMPRESSION_STATUS_END || s.src_size || s.dst_size != 1) { puts("brotli stream failed"); return 1; }
    puts("compression ok"); return 0;
}
