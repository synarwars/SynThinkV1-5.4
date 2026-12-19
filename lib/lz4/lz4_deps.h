/* SPDX-License-Identifier: GPL-2.0-only OR BSD-2-Clause */
#ifndef __LZ4_DEPS_H__
#define __LZ4_DEPS_H__

#include <linux/build_bug.h>
#include <linux/compiler.h>
#include <linux/string.h>
#include <linux/types.h>

#pragma push_macro("current")
#undef current

#define LZ4LIB_VISIBILITY static __maybe_unused
#define LZ4_PUBLISH_STATIC_FUNCTIONS
#define LZ4_USER_MEMORY_FUNCTIONS
#define LZ4_HEAPMODE 1
#define LZ4HC_HEAPMODE 1

static void *LZ4_malloc(size_t s) { return NULL; }
static void *LZ4_calloc(size_t n, size_t s) { return NULL; }
static void LZ4_free(void *p) { }

#ifdef CONFIG_HAVE_EFFICIENT_UNALIGNED_ACCESS
#define LZ4_FORCE_MEMORY_ACCESS 0
#else
#define LZ4_FORCE_MEMORY_ACCESS 1
#endif
#define optimize(level)
#define LZ4_FORCE_NOINLINE static noinline
#define LZ4_DISABLE_DEPRECATE_WARNINGS 1

#define LZ4_compress_fast __lz4_compress_fast
#define LZ4_compress_default __lz4_compress_default
#define LZ4_compress_destSize __lz4_compress_destSize
#define LZ4_resetStream __lz4_resetStream
#define LZ4_loadDict __lz4_loadDict
#define LZ4_saveDict __lz4_saveDict
#define LZ4_compress_fast_continue __lz4_compress_fast_continue
#define LZ4_decompress_safe __lz4_decompress_safe
#define LZ4_decompress_safe_partial __lz4_decompress_safe_partial
#define LZ4_setStreamDecode __lz4_setStreamDecode
#define LZ4_decompress_safe_continue __lz4_decompress_safe_continue
#define LZ4_decompress_safe_usingDict __lz4_decompress_safe_usingDict
#define LZ4_compress_HC __lz4_compress_HC
#define LZ4_resetStreamHC __lz4_resetStreamHC
#define LZ4_loadDictHC __lz4_loadDictHC
#define LZ4_compress_HC_continue __lz4_compress_HC_continue
#define LZ4_saveDictHC __lz4_saveDictHC

static __maybe_unused int LZ4_compress_destSize_extState(void *state,
	const char *src, char *dst, int *srcSizePtr, int targetDstSize,
	int acceleration);

#include "upstream/lz4.h"
#endif
