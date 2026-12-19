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
