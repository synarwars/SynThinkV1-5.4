// SPDX-License-Identifier: GPL-2.0-only OR BSD-2-Clause
/*
 * LZ4 HC kernel entry points. Compression implementation is upstream v1.11.1.
 */
#include "lz4_deps.h"

static int LZ4_compressBound(int isize)
{
	return LZ4_COMPRESSBOUND(isize);
}

#include "upstream/lz4hc.c"
#include "lz4_kernel_api.h"

/* Kernel ABI workspace sizes used by the crypto LZ4HC wrapper. */
#include <linux/lz4.h>

#include <linux/bug.h>
#include <linux/export.h>
#include <linux/module.h>

static_assert(sizeof(LZ4_streamHC_t) == LZ4_STREAMHC_MINSIZE);
static_assert(LZ4_STREAMHC_MINSIZE == LZ4HC_MEM_COMPRESS);
static_assert(LZ4_STREAMHC_EXTSIZE == LZ4HC_MEM_COMPRESS_OPT);

static size_t lz4hc_state_size(int level)
{
	return level >= LZ4HC_CLEVEL_OPT_MIN ?
		LZ4_STREAMHC_EXTSIZE : sizeof(LZ4_streamHC_t);
}

static bool lz4hc_state_misaligned(const void *state)
{
	return WARN_ON_ONCE(!LZ4_isAligned(state, LZ4_streamHC_t_alignment()));
}

int LZ4_compress_HC(const char *src, char *dst, int srcSize, int dstCapacity,
		    int compressionLevel, void *wrkmem)
{
	LZ4_streamHC_t *state;

	if (!src || !dst || !wrkmem || srcSize < 0 ||
	    srcSize > LZ4_MAX_INPUT_SIZE || dstCapacity < 0)
		return 0;
	if (lz4hc_state_misaligned(wrkmem))
		return 0;
	state = LZ4_initStreamHC(wrkmem, lz4hc_state_size(compressionLevel));
	if (!state)
		return 0;
	return LZ4_compress_HC_extStateHC_fastReset(state, src, dst, srcSize,
						    dstCapacity, compressionLevel);
}
EXPORT_SYMBOL(LZ4_compress_HC);

void LZ4_resetStreamHC(LZ4_streamHC_t *streamHCPtr, int compressionLevel)
{
	if (!streamHCPtr || lz4hc_state_misaligned(streamHCPtr))
		return;
	if (LZ4_initStreamHC(streamHCPtr, lz4hc_state_size(compressionLevel)))
		LZ4_setCompressionLevel(streamHCPtr, compressionLevel);
}
EXPORT_SYMBOL(LZ4_resetStreamHC);

int LZ4_loadDictHC(LZ4_streamHC_t *streamHCPtr, const char *dictionary,
		   int dictSize)
{
	if (!streamHCPtr || lz4hc_state_misaligned(streamHCPtr) ||
	    dictSize < 0 || (dictSize && !dictionary))
		return 0;
	return __lz4_loadDictHC(streamHCPtr, dictionary, dictSize);
}
EXPORT_SYMBOL(LZ4_loadDictHC);

int LZ4_compress_HC_continue(LZ4_streamHC_t *streamHCPtr, const char *src,
			     char *dst, int srcSize, int maxDstSize)
{
	if (!streamHCPtr || !src || !dst || lz4hc_state_misaligned(streamHCPtr) ||
	    srcSize < 0 || srcSize > LZ4_MAX_INPUT_SIZE || maxDstSize < 0)
		return 0;
	return __lz4_compress_HC_continue(streamHCPtr, src, dst, srcSize,
					  maxDstSize);
}
EXPORT_SYMBOL(LZ4_compress_HC_continue);

int LZ4_saveDictHC(LZ4_streamHC_t *streamHCPtr, char *safeBuffer,
		   int maxDictSize)
{
	if (!streamHCPtr || lz4hc_state_misaligned(streamHCPtr) ||
	    maxDictSize < 0 || (maxDictSize && !safeBuffer))
		return 0;
	return __lz4_saveDictHC(streamHCPtr, safeBuffer, maxDictSize);
}
EXPORT_SYMBOL(LZ4_saveDictHC);

MODULE_LICENSE("Dual BSD/GPL");
MODULE_DESCRIPTION("LZ4 HC compressor");
