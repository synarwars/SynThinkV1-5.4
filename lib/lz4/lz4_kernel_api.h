/* SPDX-License-Identifier: GPL-2.0-only OR BSD-2-Clause */
#ifndef __LZ4_KERNEL_API_H__
#define __LZ4_KERNEL_API_H__

#undef LZ4_compress_fast
#undef LZ4_compress_default
#undef LZ4_compress_destSize
#undef LZ4_resetStream
#undef LZ4_loadDict
#undef LZ4_saveDict
#undef LZ4_compress_fast_continue
#undef LZ4_decompress_safe
#undef LZ4_decompress_safe_partial
#undef LZ4_setStreamDecode
#undef LZ4_decompress_safe_continue
#undef LZ4_decompress_safe_usingDict
#undef LZ4_compress_HC
#undef LZ4_resetStreamHC
#undef LZ4_loadDictHC
#undef LZ4_compress_HC_continue
#undef LZ4_saveDictHC
#undef optimize
#pragma pop_macro("current")

typedef union LZ4_streamHC_u LZ4_streamHC_t;
int LZ4_compress_HC(const char *src, char *dst, int srcSize, int dstCapacity,
		    int compressionLevel, void *wrkmem);
void LZ4_resetStreamHC(LZ4_streamHC_t *streamHCPtr, int compressionLevel);
int LZ4_loadDictHC(LZ4_streamHC_t *streamHCPtr, const char *dictionary,
		   int dictSize);
int LZ4_compress_HC_continue(LZ4_streamHC_t *streamHCPtr, const char *src,
			     char *dst, int srcSize, int maxDstSize);
int LZ4_saveDictHC(LZ4_streamHC_t *streamHCPtr, char *safeBuffer,
		   int maxDictSize);
#endif
