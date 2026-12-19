# SPDX-License-Identifier: GPL-2.0-only
# LZ4 v1.11.1 core with kernel-native HC ABI retained
ccflags-y += -I $(src)/freestanding \
	-O2 -DLZ4_FREESTANDING=1 -DLZ4_FAST_DEC_LOOP=1 \
	-DLZ4_STATIC_LINKING_ONLY_DISABLE_MEMORY_ALLOCATION=1

obj-y += lz4.o
obj-$(CONFIG_LZ4HC_COMPRESS) += lz4hc_compress.o

# ARM64 NEON LZ4 decompression backend. Both conditions are required:
# lz4accel.c references the NEON entry points only when kernel NEON is enabled.
ifeq ($(CONFIG_ARM64),y)
ifeq ($(CONFIG_KERNEL_MODE_NEON),y)
obj-y += $(addprefix lz4armv8/, lz4accel.o lz4armv8.o)
endif
endif

# HC pulls shared upstream decoder tables which are unused in this object.
CFLAGS_lz4hc_compress.o += $(call cc-disable-warning, unused-const-variable)
