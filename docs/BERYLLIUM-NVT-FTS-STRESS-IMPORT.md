# Beryllium NVT & FTS STRESS — isolated tuning track

## Purpose

This branch is a separate experimental track for importing and validating the smooth-performance configuration from `synarwars/SynThinkV1-4.9`.

It must not modify or trigger the accepted baseline work on `main` or the DT2W/touch baseline associated with Actions run #60.

## Branch isolation

- Branch: `experiment/beryllium-nvt-fts-stress`
- Base: `main` at branch creation.
- Scope: CPU & Scheduler, GPU, Memory, Thermal, and I/O only.
- Device: POCO F1 / beryllium / Snapdragon 845.
- Outputs required: separate NVT and FTS test ZIPs, clearly named STRESS.
- Do not merge this branch into `main` until the user accepts the test results.

## Required source-import rule

Import the actual implementation and configuration from `synarwars/SynThinkV1-4.9`, not a re-creation from parameter descriptions. Preserve the original file paths and relevant commit provenance. Adapt only what is required for the 5.4 target and document each adaptation.

**Reference repository is accessible and pinned for this audit:** `synarwars/SynThinkV1-4.9/main` at tree/commit `db60078771fec9b58792bcab49c4429d0d58d64f`. Verified reference files include `arch/arm64/configs/beryllium_defconfig`, `drivers/gpu/msm/kgsl_pwrctrl.c`, `drivers/gpu/msm/kgsl_pwrscale.c`, `drivers/thermal/Kconfig`, `drivers/block/zram/Kconfig`, `block/Kconfig.iosched`, and `kernel/sched/cpufreq_schedutil.c`.

## Current port status (2026-12-19)

- Target configuration is `arch/arm64/configs/vendor/synthink_defconfig`, not the V1-4.9 `arch/arm64/configs/beryllium_defconfig`. The 5.4 tree also layers Xiaomi beryllium and SDM845 config fragments.
- Verified baseline overlap: WALT, schedutil, ZSMALLOC, ZRAM, thermal step-wise/low-limits, CPU/devfreq thermal, TSENS, QTI thermal limits, KGSL, Qualcomm BW/cache/memlat devfreq governors, and UFS are already present in the 5.4 target config.
- Applied in the isolated branch: KGSL idle timeout changed from 80 to 58 (matches the requested experimental tuning), and `CONFIG_THERMAL_DEFAULT_GOV_USER_SPACE=y` was added to match the reference defconfig's thermal default. These changes are experimental and still require runtime/build validation.
- Not yet ported: schedutil up/down timing and CPU boost runtime values; task placement/screen-state floors; GPU power-level/Adreno boost runtime policy; swappiness/ZRAM writeback runtime setup; thermal zone/trip/mitigation tables; I/O scheduler selection and expiry values.
- Important compatibility differences: V1-4.9 has `CONFIG_SCHED_TUNE`, `CONFIG_CGROUP_SCHEDTUNE`, `CONFIG_CPU_BOOST`, and `CONFIG_QCOM_DEVFREQ_DEVBW` entries that are absent by those exact names in the 5.4 defconfig. Do not inject those symbols until the 5.4 Kconfig and implementation equivalents are verified. V1-4.9's `CONFIG_THERMAL_QPNP`, `CONFIG_THERMAL_QPNP_ADC_TM`, `CONFIG_MSM_GPUCC_SDM845`, and `CONFIG_SCSI_UFS_QCOM_ICE` names also do not appear in the target config; the target uses newer/different symbol names for some functions.
- The KGSL, thermal, scheduler and ZRAM source files are kernel-version-specific. They must be ported as reviewed changes, not replaced wholesale with 4.9 files.

## Commits already made on the isolated branch

- `c6deb24549140d3ad7d2e8a1200476c67a064e65` — align KGSL idle timeout and thermal default.
- `d124cc27f39dd343dd825a657e6918a19e365c70` — make build output directory configurable through `SYNTHINK_OUT_DIR`.
- `b73b889e1ea26208aaf8590d746cb1fe35871585` — add separate NVT/FTS STRESS workflow and artifact names.
- `5f576ff9144a7ac75e650b2aabc7b47f49d30358` — pin BakaSU integration in the STRESS workflow.

The STRESS workflow uses `out-stress`, a distinct concurrency group with cancellation disabled, and a NVT/FTS matrix on separate runners. It does not reuse or cancel the baseline workflow's output directory or concurrency group.

## Import checklist

- [ ] CPU & Scheduler: WALT/schedtune, schedutil tunables, screen-state floor/release, task placement.
- [ ] GPU: KGSL/Adreno power levels, devfreq, idle timeout, Adreno boost.
- [ ] Memory: swappiness, ZRAM compressor, zsmalloc, writeback.
- [ ] Thermal: cooling devices, thermal zones, throttling tables and runtime policy.
- [ ] I/O: block scheduler and expiry tunables.
- [ ] Record V1.4.9 source commit and every imported path.
- [ ] Check API/Kconfig/DT compatibility with this 5.4 tree.
- [ ] Keep boot/display/touch/DT2W files unchanged.
- [ ] Build NVT and FTS independently and publish separate STRESS artifacts.
- [ ] Compare boot, touch, thermal, battery, frame-time and I/O behavior against the accepted baseline.

## Build isolation requirements

The STRESS workflow must:
1. Trigger only for `experiment/beryllium-nvt-fts-stress` (plus manual dispatch).
2. Use a dedicated output directory such as `out-stress`, never the baseline `out`.
3. Use a distinct concurrency group and artifact names.
4. Build NVT and FTS as separate variants and retain separate logs/ZIPs.
5. Never cancel or replace a baseline workflow run.
6. Run config/source checks before compilation; fail rather than silently dropping unsupported settings.

## Acceptance gate

No change is considered a stuttering fix until repeatable before/after frame-time or equivalent device measurements show improvement without regression in boot, panel, NVT/FTS touch, DT2W, thermal safety, or stability.


## Follow-up source audit and isolation cleanup

Pinned source tree: `synarwars/SynThinkV1-4.9/main`, tree SHA `db60078771fec9b58792bcab49c4429d0d58d64f`.

### Verified source facts

- CPU & Scheduler: source defconfig enables WALT, schedtune/cgroup schedtune, schedutil and CPU_BOOST. It does **not** enable `CONFIG_CPU_INPUT_BOOST`; the standalone `drivers/cpufreq/cpu_input_boost.c` implementation exists but is not proven active by that defconfig. Its Kconfig defaults are 100 ms input and 1000 ms wake, with cluster frequencies defaulting to zero.
- GPU: source includes KGSL power-control/power-scaling code and `sdm845-gpu.dtsi`. Its DTS declares initial power level 5 and idle timeout 64 ms, with the Adreno power-level table defined in that DTS. Do not overwrite the target's 58 ms idle timeout based on this source default.
- Memory: source defconfig enables ZRAM and ZSMALLOC. The source ZRAM Kconfig supports writeback, but the source defconfig does not enable `CONFIG_ZRAM_WRITEBACK`; enabling it in this STRESS branch is an explicit experiment, not a copied V1-4.9 default.
- Thermal: source defconfig enables thermal, user-space default thermal governor, step-wise/low-limits governors, CPU/devfreq thermal, TSENS and QTI thermal features.
- I/O: source tree contains legacy `deadline-iosched.c`; its source defaults are `HZ/2` read expiry and `5*HZ` write expiry. These are not 50/200 ms. The 5.4 target uses `mq-deadline`, so values require a compatible port/configuration, not file replacement.
- The source tree contains `drivers/cpufreq/cpu_input_boost.c`, `cpu-boost.c`, WALT implementation, KGSL, ZRAM and thermal files. Several target equivalents have changed paths/APIs; wholesale replacement is unsafe and has not been done.

### Isolation corrections made

- Restored `.github/workflows/synthink-build.yml` byte-for-byte from `main` on this branch (commit `7d85627e7f6c570aa45d293b99a6911c9a91c4ea`).
- Removed the obsolete duplicate `.github/workflows/synthink-stress.yml` (commit `ac506725d7bfcd96caeb38905dcf3ec823b904a1`). The retained matrix workflow is `.github/workflows/synthink-stress-build.yml`; it uses a distinct `out-stress` directory and `cancel-in-progress: false`.
- Wired `arch/arm64/configs/vendor/xiaomi/beryllium-stress.config` into the retained STRESS workflow (commit `9a62ef8e038394efb0d7f07b208380ef0c624969`), so its ZRAM writeback setting is merged and verified during the isolated build.
- No NVT/FTS touch, display, bootanimation, blackscreen, or DT2W source was intentionally modified by this tuning import.

### Current status

- [x] Separate NVT/FTS STRESS branch and isolated output directory.
- [x] Baseline build workflow restored unchanged on the experiment branch.
- [x] One retained STRESS matrix workflow; obsolete duplicate removed.
- [x] ZRAM writeback fragment connected to the retained workflow.
- [ ] CPU & Scheduler runtime settings ported and verified.
- [ ] GPU runtime policy ported and verified.
- [ ] Memory runtime settings (including swappiness/compressor/writeback) fully verified.
- [ ] Thermal tables/runtime policy ported and verified.
- [ ] mq-deadline runtime expiry and scheduler selection ported and verified.
- [ ] NVT and FTS builds completed and artifacts checked.

Do not mark a category complete based only on a Kconfig symbol or a DTS default. Each category requires the final resolved `.config`, source/DT changes, and build evidence.
