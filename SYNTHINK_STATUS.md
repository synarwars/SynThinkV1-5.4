# SynThinkV1 — Build and Bring-up Status

Baseline: `6730a4b90cacd2f48ca1a10ec56b0d754b4f6404` (known-booting POCO F1 baseline reported by device owner).

## Implemented in source

- Kernel identity: `SynThinkV1`; local version suffix `-SynThinkV1`.
- Device config renamed to `arch/arm64/configs/vendor/synthink_defconfig`; build scripts default to this config.
- Build banner is emitted once by `compile.sh`: SynThink wordmark, lamp accent, and `by @synarwars`.
- Build metadata defaults to `synarwars` / `SynThinkV1`.
- ThinLTO configuration is requested and checked by CI: `CONFIG_LTO=y`, `CONFIG_LTO_CLANG=y`, `CONFIG_THINLTO=y`. The tree's generated config also carries `CONFIG_LTO_CLANG_THIN=y`.
- GitHub Actions workflow installs ZyC Clang `15.0.7-20260801`, builds host LZ4 `v1.11.1`, compiles arm64 with `LLVM=1 LLVM_IAS=1`, and packages AnyKernel3 for POCO F1 / beryllium.
- Device installer checks `beryllium` / `PocoF1`, targets the A-only boot partition `/dev/block/bootdevice/by-name/boot`, and disables slot-device handling.
- FocalTech firmware includes and FT8719 Pramboot were restored from matching public beryllium source references; firmware bytes were not fabricated.
- FocalTech null-state checks in `focaltech_flash.c` were corrected from `&&` to `||`.
- CI serializes beryllium builds and cancels superseded runs.

## Successful build — 2026-12-18

- Workflow: `SynThinkV1 beryllium build`, run `50245777940` (run #11).
- Built commit: `160f54fb9452daef202c93077c783f097ee08039`.
- Result: all workflow steps succeeded, including ZyC Clang installation, host LZ4 1.11.1 build, kernel compilation, flashable ZIP checks, and artifact upload.
- Kernel image: `Image.gz-dtb` (23,879,169 bytes).
- Recovery package: `SynThinkV1-OC805.zip` (24,658,963 bytes).
- SHA-256: `179e00f6c39f705fa53c2848a375b74f7eae6193a6f64140332fe84ff63aebb8`.
- ZIP integrity check passed. Installer content was inspected and confirms beryllium/PocoF1 device checks, A-only boot partition, and `IS_SLOT_DEVICE=0`.
- Build warnings (non-fatal): misleading indentation in `fs/crypto/policy.c`, unused `vreg_fail` label in DSI display, and static `embms_tm_multicast_recv` export warning.

## Still not device-verified

- The successful CI build and ZIP structure do not prove physical flash/boot success. The package has not been flashed or boot-tested on the POCO F1.
- FTS/NVT touch, DT2W, IRQ/reset/regulator and suspend/resume behavior require real panel/device logs. Presence of both drivers and inclusion of firmware do not prove every panel variant works.
- Severe stuttering requires runtime evidence across CPUFreq/scheduler, KGSL/devfreq, memory reclaim/ZRAM, storage I/O and thermal throttling. No blind voltage/frequency changes were made.
- Camera, USB data/transfer, charging and thermal behavior remain untested on-device.
- Host LZ4 utility is upgraded to 1.11.1. The kernel's in-tree `lib/lz4` has not been replaced; that is a separate compatibility-sensitive change.
- The successful build is the default OC805 variant only; other variants have not been built/validated.

## Next work

1. Preserve the known-booting baseline and flash only on POCO F1 (beryllium) with a recovery backup available.
2. Collect targeted `dmesg`/logcat evidence for FTS/NVT, DT2W, stutter, thermal, GPU, camera, USB and charging issues; make narrowly scoped fixes against the matching hardware sources.
3. Build and inspect additional variants only after the default package is device-tested.
4. Mark any hardware feature fixed only after an actual device test.
