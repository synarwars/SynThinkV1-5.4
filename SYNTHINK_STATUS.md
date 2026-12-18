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
