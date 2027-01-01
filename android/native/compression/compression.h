// The part of Apple's compression interface this game calls, over the open LZFSE and Brotli libraries.
#pragma once
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef enum { COMPRESSION_LZFSE = 0x801, COMPRESSION_BROTLI = 0xB02 } compression_algorithm;
typedef enum { COMPRESSION_STREAM_ENCODE = 0, COMPRESSION_STREAM_DECODE = 1 } compression_stream_operation;
typedef enum { COMPRESSION_STREAM_FINALIZE = 1 } compression_stream_flags;
typedef enum { COMPRESSION_STATUS_OK = 0, COMPRESSION_STATUS_ERROR = -1, COMPRESSION_STATUS_END = 1 } compression_status;
typedef struct { uint8_t *_Nonnull dst_ptr; size_t dst_size; const uint8_t *_Nonnull src_ptr; size_t src_size; void *_Nullable state; } compression_stream;
size_t compression_decode_scratch_buffer_size(compression_algorithm a);
size_t compression_decode_buffer(uint8_t *_Nonnull dst, size_t room, const uint8_t *_Nonnull src, size_t size, void *_Nullable scratch, compression_algorithm a);
size_t compression_encode_buffer(uint8_t *_Nonnull dst, size_t room, const uint8_t *_Nonnull src, size_t size, void *_Nullable scratch, compression_algorithm a);
compression_status compression_stream_init(compression_stream *_Nonnull s, compression_stream_operation op, compression_algorithm a);
compression_status compression_stream_process(compression_stream *_Nonnull s, int flags);
compression_status compression_stream_destroy(compression_stream *_Nonnull s);
#ifdef __cplusplus
}
#endif
