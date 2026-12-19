# SPDX-License-Identifier: GPL-2.0-only
# LZ4 v1.11.1 core with kernel-native HC ABI retained
ccflags-y += -O3 -DLZ4_FREESTANDING=1 -DLZ4_FAST_DEC_LOOP=1 \
	-DLZ4_STATIC_LINKING_ONLY_DISABLE_MEMORY_ALLOCATION=1

obj-y += lz4.o
obj-$(CONFIG_LZ4HC_COMPRESS) += lz4hc_compress.o
