# SynThinkV1 — Build and Bring-up Status

Baseline: `6730a4b90cacd2f48ca1a10ec56b0d754b4f6404` (known-booting POCO F1 baseline reported by device owner).

## Implemented in source

- Kernel identity: `SynThinkV1`; local version suffix `-SynThinkV1`.
- Device config renamed to `arch/arm64/configs/vendor/synthink_defconfig`; build scripts default to this config.
- Build banner is emitted once by `compile.sh`: SynThink wordmark, lamp accent, and `by @synarwars`.
- Build metadata defaults to `synarwars` / `SynThinkV1`.
- ThinLTO configuration is requested and checked by CI using the Linux 5.4 symbols: `CONFIG_LTO=y`, `CONFIG_LTO_CLANG=y`, `CONFIG_THINLTO=y`. `CONFIG_LTO_CLANG_THIN` is not a valid symbol in this tree and must not be treated as enabled.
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


## Regression report and display reference update — 2026-12-18

### Device report
- Device owner reports the OC805 recovery package reaches the POCO logo and then the display becomes black.
- Therefore the previous CI success is only a successful compile/package result; it is NOT a successful device boot. The earlier package must be treated as a failed device candidate, not a release.
- Touch/DT2W (NVT and FTS), stuttering and component-level runtime checks remain unverified.

### Akedore-NEO comparison
Reference: https://github.com/umrsrn1318/akedore-neo (Linux 5.4.302 for beryllium).
- The beryllium panel definition files for Tianma NT36672A and EBBG FT8719 are byte-identical between the two trees.
- The beryllium pinctrl file is also byte-identical.
- The shared Xiaomi display overlay differed: SynThink declared only DSI mux byte/pixel clocks, while Akedore declares the two mux clocks PLUS `BYTECLK_SRC_0_CLK` and `PCLK_SRC_0_CLK`, with `src_byte_clk0` and `src_pixel_clk0` names. The Qualcomm SDM845 display base DTSI already declares these four clock resources.
- Applied the narrowly scoped Akedore-equivalent four-clock DSI overlay to `arch/arm64/boot/dts/xiaomi/common/xiaomi-common-sde-display.dtsi` in commit `64e970dc12eb32496a592f450d5a88b8e940eef2`. This is a plausible display-init correction, not yet proven to fix the black screen.
- Akedore also contains broader DSI panel-driver changes and a different panel/PM lifecycle implementation. Those changes were NOT wholesale-copied because they touch display power, reset, suspend/resume and panel state; they require dependency/config review before porting.
- Akedore's beryllium board DTS has other differences (charger limits, charger QC2 table typo correction, TI YCRC setting, thermal-policy additions). They are not being mixed into the display recovery patch.

### CI trigger update
- Added Xiaomi/QCOM DTS, techpack display and NVT touchscreen paths to the workflow trigger in commit `0ef7c6ca6f64b3fd6d02133e4bff2c31a25d02aa`, so future display/touch source changes actually launch a build.

### Remaining device validation
1. Wait for CI to compile and package the four-clock display candidate; inspect its artifact before installation.
2. Test only with a recoverable boot backup and exact beryllium device. If it still goes black, collect early boot logs (pstore/ramoops, last_kmsg if present) and identify the panel/controller variant before further DSI changes.
3. Audit FTS and NVT probe, I2C identity, IRQ, reset GPIO, regulators, firmware update result, input registration and suspend/resume/DT2W paths separately. Do not enable both controllers against one panel without confirming the board's actual touchscreen node.
4. Run controlled stutter and component checks only after the kernel reaches Android: CPUFreq/WALT, KGSL/devfreq, memory pressure/ZRAM, I/O latency, thermal throttling, camera, USB/MTP and charging.
5. No feature is marked fixed until it passes a device test.


### Touchscreen source-level audit (not a device test)

- Defconfig has both `CONFIG_TOUCHSCREEN_NT36XXX_MI845=y` and `CONFIG_TOUCHSCREEN_FTS_MI=y`; NVT ESD protection is disabled. Both I2C child nodes are declared on `qupv3_se14_i2c` and share reset GPIO 32 / interrupt GPIO 31. Akedore's matching beryllium DTS has the same two nodes, so this alone is not evidence that both controllers can operate simultaneously on one physical panel. Actual controller identity must be read from the device.
- NVT driver hardcodes `WAKEUP_GESTURE=1`. Its suspend path calls `enable_irq_wake(ts->client->irq)` unconditionally, while the current NVT source contains no matching `disable_irq_wake()` call in its resume path. It also sends the gesture-mode command regardless of the current `gesture_enabled` flag. This is a concrete source-level wake-state imbalance to fix in a separate, isolated touchscreen change after the display candidate build; it is not yet runtime-confirmed.
- FTS gesture support has explicit suspend/resume handling. Its PM callbacks conditionally pair `enable_irq_wake()` and `disable_irq_wake()` based on `lpwg_mode`. However, this does not establish that the installed panel is FTS or that the firmware/IRQ path works on the user's device.
- No touch, DT2W, wake-from-suspend, or panel-controller test has been performed on hardware.


## Toolchain isolation — 2026-12-18

- Audited `.github/workflows/synthink-build.yml`, `compile.sh`, and `gcompile.sh` for Clang selection.
- CI downloads ZyC Clang 15.0.7 into an isolated runner-temp directory and prepends that toolchain's `bin` directory to `PATH`.
- Found a legacy fallback in `compile.sh`: when the configured Clang directory was missing, it silently selected whichever `clang` was on the host `PATH`. This could select Ubuntu/system Clang rather than ZyC.
- Removed that fallback. Clang builds now fail closed unless the configured compiler exists and reports version 15.0.7. This prevents accidental mixing with an older/system Clang.
- `gcompile.sh` is a separate ARM GNU GCC build wrapper, not a second Clang installation; it remains available and is not used by the Clang CI workflow.
- No bundled legacy Clang binary or second in-repository Clang toolchain was identified by the repository code search. CI run #13 was queued for the updated script; successful compile is still pending.


## Host LZ4 isolation audit — 2026-12-18

- The workflow previously compiled LZ4 v1.11.1 and installed it system-wide with `sudo make install` (normally under `/usr/local`). A runner-provided `/usr/bin/lz4` could therefore coexist, creating ambiguity if PATH order changed.
- Changed CI to install host LZ4 v1.11.1 into an isolated `$RUNNER_TEMP/lz4` prefix, prepend that exact `bin` directory to GitHub Actions PATH, and assert that `command -v lz4` resolves to the isolated binary before kernel compilation.
- This removes system LZ4 selection ambiguity without deleting or modifying runner packages.
- The kernel's in-tree `lib/lz4` remains separate from the host `lz4` executable used by build scripts. It was deliberately not replaced or deleted; kernel compression/decompression code must remain version-compatible with the kernel source.
- Change committed as `bd6a8a36be611d37425aec47e8844a9e680c2c66`. CI validation is pending; host LZ4 version/path must be confirmed in the next completed run.


## Verified Clang/LZ4 build and display candidate — 2026-12-18

- CI run #14, commit `bd6a8a36be611d37425aec47e8844a9e680c2c66`, completed successfully.
- CI log confirms the selected compiler is `ZyC clang version 15.0.7`; no system/legacy Clang fallback is used.
- CI built upstream host LZ4 tag `v1.11.1`, installed it under the isolated runner temporary prefix, and logged `lz4 v1.11.1`. PATH assertion selected that exact executable before kernel build.
- The host LZ4 command/library and the kernel's in-tree `lib/lz4` are separate components. The kernel's in-tree LZ4 implementation remains from this Linux 5.4 source tree; replacing it with userspace LZ4 source is not an API-compatible drop-in and is not performed.
- The CI compile log shows kernel build steps compiling `crypto/lz4.o`, `lib/lz4/lz4_compress.o`, `lib/lz4/lz4_decompress.o`, and `lib/decompress_unlz4.o`; kernel image `Image.gz-dtb` was produced. ZIP integrity and beryllium installer checks passed.
- CI artifact: `SynThinkV1-beryllium-build`; recovery package inside is `SynThinkV1-OC805.zip`; package SHA-256 `612b13f7033f181d1bd68e295e95c500e6452e2016e92cd5c4791fb12dbfd847`.
- The defconfig contained `CONFIG_LTO_CLANG_THIN=y`, but Linux 5.4.302's Kconfig does not define that symbol. The supported Linux 5.4 equivalent is `CONFIG_THINLTO=y`, alongside `CONFIG_LTO=y` and `CONFIG_LTO_CLANG=y`. Removed the unsupported symbol rather than leaving a silently ignored 5.15-style option.
- Updated CI checks to assert the actual supported ThinLTO symbol and verify the generated config reports Clang 15.0.7. Removed the fixed `JOBS=4` override so `compile.sh` defaults to `-j$(nproc --all)`.
- Display: the DSI overlay contains the four clock resources compared with Akedore reference and was included in this successful compile. This is a compiled display candidate only, not proof that the POCO F1 panel black-screen issue is fixed. Device boot/panel test is still required.
- Touchscreen, DT2W, severe stutter and other hardware behavior remain unverified on-device. Do not mark fixed without device logs and testing.


## Full bring-up audit checkpoint — 2026-12-18

### Current repository head and CI
- Audited head: `1bcd3404c1561f13bd4c05bf0de798a0a60710ac`.
- Current workflow run: [#17](https://github.com/synarwars/SynThinkV1-5.4/actions/runs/50341881798), still in progress at this checkpoint.
- Workflow setup completed successfully for ZyC Clang 15.0.7, isolated host LZ4 1.11.1, and AnyKernel3 checkout. Kernel compile, ZIP verification, and artifact upload were not yet complete.
- This is build-pipeline evidence only. The device-reported black screen after the POCO logo remains an open boot regression.

### Subsystem audit matrix

| Area | Current source/config evidence | Required acceptance gate |
|---|---|---|
| Display / DSI / panel | Xiaomi DSI overlay contains the four clock resources ported from the Akedore comparison. Tianma and EBBG panel DTS files exist. | Preserve known-good panel timings and lifecycle; validate early DSI clocks, regulators, reset, panel-on sequence, backlight and first frame on device. |
| Qualcomm display stack | Defconfig enables `CONFIG_DRM=y`, `CONFIG_DRM_MIPI_DSI=y`, and vendor KGSL, while generic `CONFIG_DRM_MSM` is disabled. This alone does not establish a fault because this tree may use Qualcomm techpack display; resolve the actual Kconfig/Makefile dependency chain before changing symbols. | Confirm the SDM845 vendor SDE/MDSS display objects are selected and linked, and verify required DTS clocks/IRQs/regulators. |
| GPU | `CONFIG_QCOM_KGSL=y`, A630 legacy SQE enabled. | Confirm KGSL probe, firmware/SQE load, IOMMU, devfreq and userspace GPU initialization after Android reaches userspace. |
| NVT + FTS | Both `CONFIG_TOUCHSCREEN_NT36XXX_MI845=y` and `CONFIG_TOUCHSCREEN_FTS_MI=y`; both DTS child nodes are present on SE14 and share GPIO 31/32. | Keep both driver implementations available. Resolve actual controller identity and binding behavior without silently dropping either driver; test I2C probe, IRQ, reset, regulators, firmware, input registration, DT2W and suspend/resume. |
| NVT wake | Source audit previously found unconditional NVT `enable_irq_wake()` and no matching disable in resume; gesture command path also needs to honor the configured gesture state. | Patch only after reviewing the complete suspend/resume locking and IRQ-enable state machine; test repeated suspend/resume and wake cycles. |
| FTS | FTS MI driver and FT8719/FT5452 upgrade handlers plus firmware assets are present. | Verify actual chip ID and firmware selection; test touch reports, IRQ polarity, reset timing, gesture mode and wake cycles. |
| LZ4 | CI builds isolated userspace LZ4 1.11.1; kernel uses its own in-tree `lib/lz4`. Kernel defconfig enables `CONFIG_LZ4_COMPRESS`, `CONFIG_LZ4_DECOMPRESS`, `CONFIG_DECOMPRESS_LZ4` and `CONFIG_CRYPTO_LZ4`. | Do not replace kernel APIs with userspace LZ4. Audit kernel call sites, stack use and deprecated API use; validate ZRAM and decompression paths with kernel-side tests and device workload. |
| Clang / ThinLTO | CI installs ZyC Clang 15.0.7; script fails closed on missing/wrong version. Workflow asserts `CONFIG_LTO=y`, `CONFIG_LTO_CLANG=y`, `CONFIG_THINLTO=y` and compiler version metadata. | Require full clean build and inspect linker/build warnings; compare boot behavior with a known-good non-LTO or baseline build only as a controlled diagnostic, not by guessing. |
| CPU / scheduler / stutter | Default governor is schedutil; earlier input-boost behavior was made opt-in. | Profile CPUFreq/WALT, input boost, IRQ load, KGSL/devfreq, memory reclaim, ZRAM, I/O and thermal throttling after boot. |
| Recovery installer | AnyKernel3 package checks beryllium/PocoF1 and A-only boot partition. | Verify ZIP integrity, exact target block, backup/restore behavior and package hash. Never label flashable as boot-verified. |

### Explicit no-regression rules
1. Do not change known-good display timings or replace the panel lifecycle wholesale without a source-level dependency review and evidence.
2. Do not disable NVT or FTS merely to obtain a passing build. Both source drivers remain part of the required deliverable.
3. Do not treat host LZ4 success as proof of kernel ZRAM/LZ4 runtime correctness.
4. Do not treat Clang/ThinLTO compile success, a valid ZIP, or a POCO boot logo as successful Android boot.
5. Keep the last known bootable recovery image available. A new package remains a test candidate until the device reaches homescreen and passes touch/display/suspend checks.

### Next engineering sequence
1. Finish and inspect CI #17 logs, kernel warnings, generated config and artifact hash.
2. Trace the exact Qualcomm vendor display Kconfig/Makefile path and compare it against the known-bootable SynThink-5.4 reference before changing display symbols.
3. Audit early boot and panel power sequencing while preserving the current panel timing tables.
4. Review NVT and FTS complete probe/PM/IRQ paths and shared-resource behavior; implement fixes as isolated commits.
5. Audit in-tree LZ4 API/stack usage and run kernel-side compression/decompression tests; separately validate ZRAM.
6. After each source batch, build, inspect the ZIP and record SHA-256. Hardware acceptance remains mandatory for boot, display, NVT, FTS, DT2W and performance.


## Dual touchscreen binding correction — 2026-12-18

- The active defconfig selects the MI-specific drivers: `CONFIG_TOUCHSCREEN_NT36XXX_MI845=y` and `CONFIG_TOUCHSCREEN_FTS_MI=y`.
- The active NVT MI845 driver matches only `novatek,NVT-ts_mi845`; the beryllium DTS had `novatek,NVT-ts`, so the NVT driver could not bind to its node. Corrected the NVT node compatible string to the exact MI845 driver's OF match.
- The FTS MI driver matches `focaltech,focal`, which already matches the FTS node. Both nodes remain present and both driver implementations remain enabled.
- Both controllers share reset GPIO 32 and interrupt GPIO 31. This change corrects NVT binding but does not prove probe arbitration, firmware, IRQ, touch reports, DT2W or suspend/resume. Those remain hardware acceptance tests.
- CI now watches the actual `nt36xxx_los/` active NVT driver path and validates both selected MI driver symbols and their DTS compatible strings. Pull requests targeting `main` also run the build workflow.
- No display fix, boot success, or runtime touchscreen success is claimed by this source-level correction.


## Boot-stability configuration candidate — 2026-12-18

- Compared `vendor/synthink_defconfig` with the repository's recorded known-booting baseline defconfig. The relevant optimization delta was that the current candidate enabled Clang ThinLTO while the baseline selected `CONFIG_LTO_NONE=y`.
- For the next boot candidate, restored the baseline non-LTO choice while keeping ZyC Clang 15.0.7, the current kernel sources, and the existing display clock/panel definitions unchanged.
- CI now asserts `CONFIG_LTO_NONE=y` and rejects enabled `CONFIG_LTO`, `CONFIG_LTO_CLANG`, or `CONFIG_THINLTO`. This is a controlled diagnostic to reduce variables during boot recovery, not a claim that ThinLTO caused the black screen.
- The next artifact must pass a full clean build and ZIP checks. Only a real POCO F1 boot to visible Android homescreen can establish whether this configuration improves the black-screen regression.


## Qualcomm display build-path verification — 2026-12-18

- Followed the build path from the top-level kernel Makefile through `techpack/Kbuild` into `techpack/display/Makefile`.
- For `CONFIG_ARCH_SDM845=y`, the display Makefile includes `techpack/display/config/sdm845disp.conf`, which enables the vendor SDE/DSI build variables for the techpack build. Therefore, the main generated `.config` showing `# CONFIG_DRM_MSM is not set` does not by itself mean the vendor techpack display stack was omitted.
- Verified against CI #17 job logs: `techpack/display/msm/dsi/dsi_display.o`, `dsi_panel.o`, SDE objects including `sde_kms.o`, and `techpack/display/msm/built-in.a` were compiled/archived.
- No duplicate generic MSM DRM stack was enabled in the main `.config`; do not turn on `CONFIG_DRM_MSM` in the defconfig without checking the vendor techpack build interaction.
- The display stack is present in the compiled candidate. Panel selection, early DSI clock/power sequence and visible first-frame behavior remain device-runtime questions.


## NVT/FTS shared-GPIO arbitration hardening — 2026-12-18

- Confirmed both active MI drivers request the same reset GPIO 32 and IRQ GPIO 31. The NVT MI845 node is now matched to its exact driver compatible and remains listed before the FTS node.
- The NVT probe requests the shared GPIOs, checks the NVT chip ID, and releases the GPIOs on an ID mismatch. This allows the subsequent FTS probe to claim them on FTS hardware; on NVT hardware, the NVT probe retains them and prevents the nonmatching FTS driver from resetting the controller.
- Found an FTS MI cleanup defect: the global `fts_data` pointer was assigned before hardware identification but was not cleared when probe failed or the device was removed. Added guarded pointer clearing at both cleanup sites to prevent a stale global pointer after the nonmatching FTS node fails to claim the shared GPIOs.
- CI now asserts the NVT node appears before the FTS node, in addition to checking both driver symbols and exact OF compatible strings.
- This is source-level probe arbitration and cleanup hardening. Actual controller selection, touch reports, firmware, IRQ and repeated suspend/resume still require device validation.


## NVT DT2W IRQ-wake balance fix — 2026-12-18

- Added per-device `irq_wake_enabled` state to the NVT MI845 driver.
- NVT suspend enables IRQ wake only when not already enabled and records success; resume disables IRQ wake only when the driver successfully enabled it, including the firmware-reprobe resume path.
- This removes the known unpaired/unconditional `enable_irq_wake()` call. It is a source-level correction; DT2W still requires on-device suspend/wake validation on the actual NVT panel.
- FTS panel selection, FTS input registration, display black-screen/bootanimation, and stuttering are not claimed fixed by this change.


## Device regression report #25 — 2026-12-18

- Device owner reports bootanimation is still absent; display remains black for a prolonged period even though Android eventually reaches the home-screen path.
- Normal boot only reaches the home screen after entering Safe Mode with Volume+; this is not an acceptable boot result and may indicate a userspace/service interaction in addition to the display bring-up problem.
- NVT and FTS DT2W remain nonfunctional; FTS touch input is completely unresponsive.
- Severe stuttering remains present.
- These symptoms are not marked fixed by the NVT IRQ-wake source correction. The next change must be driven by runtime evidence identifying the active panel/controller and the failing display/touch probe path. Do not enable both touch controllers to contend for the same reset/IRQ GPIOs as a substitute for controller detection.
- Bootanimation is Android userspace behavior; the kernel package alone cannot restore a missing `bootanimation.zip` or repair a bootanimation service. The persistent black display still requires early DSI/SDE/panel/backlight logs to determine whether the kernel display path is failing.


## Root reactivation — BakaSU non-GKI integration — 2026-12-18

### Root audit result
- Device report: Android 13, Linux 5.4.302-SynThinkV1 on POCO F1; Termux UID is 10197 in the untrusted-app SELinux domain.
- `command -v su` resolves only to Termux's own `/data/data/com.termux/files/usr/bin/su`; system and debug-ramdisk `su` paths are absent.
- `su -c id` reports `No su program found on this device`. No KernelSU/BakaSU/SukiSU/Magisk/APatch/SuperSU manager package was detected.
- The previous defconfig's `CONFIG_KSU=y` was not sufficient evidence of root: no BakaSU kernel source was linked into `drivers/`, and the selected tracepoint hook is unsupported on this 5.4 non-GKI kernel.

### Source changes committed
- Pinned BakaSU kernel source to commit `8b98ae9133db451b18069e162fd888742f7d2dd3`; CI now runs the upstream `kernel/setup.sh` at that exact commit and verifies the `drivers/kernelsu` link plus Kconfig/Makefile registration.
- Switched the defconfig to `CONFIG_KSU_MANUAL_HOOK=y`; disabled the GKI2-only tracepoint hook and left SUSFS disabled because its non-GKI kernel-side backport is a separate integration.
- Added the documented BakaSU manual syscall hooks to `fs/stat.c`, `fs/exec.c`, `fs/open.c`, and `kernel/reboot.c`. The Kconfig-default automatic setuid, init-rc and input hooks are asserted by CI.
- CI now asserts the BakaSU config and the compiled `out/drivers/kernelsu/kernelsu.o` object. A passing kernel build is required before this can be called integrated.

### Acceptance gate — still pending
- Source integration is committed; no new CI result has yet been observed for these commits.
- No root activation is claimed until the BakaSU object compiles, the resulting beryllium ZIP is validated and flashed, a BakaSU-compatible manager is installed, and on-device `su -c id` returns UID 0.
- The supplied `Manager-debug.zip` is a manager artifact, not a flashable kernel/root package; it cannot provide kernel-side root by itself.
- BakaSU's official guide specifies manual hooks for older non-GKI kernels and reserves tracepoint hooks for GKI 2.0 / kernel 5.10+; SUSFS is not being enabled in this 5.4 integration.
