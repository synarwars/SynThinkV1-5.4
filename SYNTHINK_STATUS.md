# SynThinkV1 — Build and Bring-up Status

Baseline: `6730a4b90cacd2f48ca1a10ec56b0d754b4f6404` (known booting baseline reported by device owner).

## Changes committed

- Kernel build identity changed to `SynThinkV1`.
- Device defconfig renamed from `vendor/hydra_defconfig` to `vendor/synthink_defconfig`.
- Defconfig requests ThinLTO:
  - `CONFIG_LTO=y`
  - `CONFIG_LTO_CLANG=y`
  - `CONFIG_LTO_CLANG_THIN=y`
- Beryllium config already selects the Xiaomi FTS-MI and Novatek NT36XXX touchscreen drivers.
- `compile.sh` now defaults to the SynThinkV1 defconfig and ZyC Clang 15.0.7 toolchain directory.
- Build banner and author line identify `SynThink` / `by @synarwars`.
- Added GitHub Actions workflow `.github/workflows/synthink-build.yml` to fetch ZyC Clang 15.0.7-20260801, build host LZ4 1.11.1, compile the kernel and produce a ZIP artifact using AnyKernel3.

## Not yet verified

- Previous GitHub Actions run `50239175249` reached kernel compilation but failed because two required FocalTech firmware include files were absent. Both matching beryllium firmware include files have now been restored from the public DX4GREY beryllium kernel source at commit `c0fda2d755504c6347b622b28aaf06afdef6c950`; their Git blob IDs match the copies in xMikkkaa/chimera_kernel_beryllium (`bf40424...` for FT8719 E10 and `f4f5398...` for FT3518 E5). They are committed at the exact paths required by this driver's config. This is source restoration, not proof of the physical panel's firmware compatibility.
- Kernel image has not yet been validated against the POCO F1 boot chain after these changes.
- Recovery ZIP has not yet been installed or boot-tested on-device.
- The kernel's in-tree `lib/lz4` implementation has NOT been replaced. The workflow upgrades the host LZ4 utility to 1.11.1; replacing in-kernel LZ4 requires API/config compatibility checks and a successful build.
- Fixed two null-pointer guard conditions in `focaltech_flash.c` (`&&` to `||`) so missing upgrade state is rejected before dereferencing it. This is source-level only and has not yet been compile-verified. NVT/FTS runtime faults and DT2W still need device logs and panel-specific validation. Both touchscreen drivers are already selected by the beryllium config; this alone does not prove their IRQ, reset, regulator, firmware, or suspend/resume wiring is correct.
- Severe stuttering still needs runtime evidence (CPUFreq/schedutil, KGSL/devfreq, memory reclaim/zram, I/O and thermal throttling). No blind frequency or voltage changes have been applied.
- Camera, USB/charging and transfer paths have not yet been hardware-tested after this branch of changes.

## Latest repository updates (2026-12-18)

- Restored `fw_ft8719_e10.i` (413,593 bytes) and `fw_ft3518_e5.i` (268,538 bytes) under `drivers/input/touchscreen/focaltech_touch_mi/include/firmware/` from a matching public beryllium kernel tree. Both blob IDs independently match a second beryllium kernel mirror.
- Updated CI path filters so changes under the FocalTech driver trigger the beryllium build workflow.
- CI now explicitly asserts all three requested ThinLTO symbols are enabled in `out/.config`.
- The GitHub Contents API commits have been accepted, but a new Actions run for the latest commit has not yet appeared in the workflow-run API. Do not claim the rebuilt kernel passed until a run for the firmware-restoration commit completes.

## Next verification sequence

1. Restore the exact matching FocalTech firmware source blobs from a trusted device/vendor source (or safely convert the driver to request_firmware with matching firmware files); then rerun the build. Do not synthesize firmware.
2. Inspect ZIP contents and installer device assertions before any flash.
3. Preserve the known-booting baseline and test only on the POCO F1 (beryllium), with a recovery backup available.
4. Capture `dmesg`/logcat around touchscreen probe, IRQ, suspend/resume and performance stalls to make targeted fixes.
5. Only mark a feature fixed after a real device test.
