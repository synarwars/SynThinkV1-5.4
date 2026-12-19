# Beryllium NVT & FTS STRESS — isolated tuning track

## Scope and isolation

- Repository: `synarwars/SynThinkV1-5.4`
- Branch: `experiment/beryllium-nvt-fts-stress`
- Reference: `synarwars/SynThinkV1-4.9/main`, tree `db60078771fec9b58792bcab49c4429d0d58d64f`
- Device: POCO F1 / beryllium / Snapdragon 845
- Separate outputs: NVT STRESS and FTS STRESS
- Dedicated output: `out-stress`
- Do not merge into `main` until the user accepts the device test.
- Accepted baseline work (bootanimation, blackscreen, DT2W and panel/touch baseline) is outside this branch's tuning scope and must remain unchanged.

## Imported / adapted tuning status

These are actual changes present in the STRESS branch, not claims of completed device validation.

### CPU & Scheduler

- [x] WALT and schedutil are enabled in the target configuration.
- [x] schedutil ramp-up is set to 1000 us and ramp-down to 10000 us in `kernel/sched/cpufreq_schedutil.c`.
- [x] Input boost duration is set to 80 ms in `kernel/sched/walt/cpu-boost.c`.
- [x] Input boost cluster frequencies are set to 1612800 kHz for CPUs 0–3 and 1766400 kHz for CPUs 4–7.
- [ ] Wake boost duration/frequencies, screen-on CPU floor, screen-off floor release, and task placement (top-app/system_server BIG, background LITTLE) are not yet implemented/verified.
- Compatibility: V1-4.9 `CONFIG_SCHED_TUNE` / `CONFIG_CGROUP_SCHEDTUNE` and `CONFIG_CPU_BOOST` do not exist under those exact names in the target config. The 5.4 tree uses WALT/UCLAMP and its own boost implementation; no 4.9 scheduler source was copied wholesale.

### GPU

- [x] KGSL and Adreno devfreq governor are enabled in the target.
- [x] KGSL idle timeout is 58 ms in the target defconfig.
- [x] SDM845 GPU initial power level is set to index 4 in `arch/arm64/boot/dts/qcom/sdm845-gpu.dtsi`.
- [ ] Requested max/min power-level limits and AdrenoBoost level 1 are not yet implemented/verified.
- Compatibility: V1-4.9's GPU DTS default was initial level 5 and idle timeout 64 ms. The STRESS values above follow the separate requested experimental profile (level 4 / 58 ms), not a blind copy of those older defaults. KGSL 4.9 source files were not transplanted over the 5.4 implementation.

### Memory

- [x] ZRAM and ZSMALLOC are enabled.
- [x] ZRAM writeback Kconfig support is enabled by the STRESS config fragment.
- [x] ZRAM default compressor is changed to LZ4 in `drivers/block/zram/zram_drv.c`.
- [ ] Swappiness 60 and runtime backing-device/writeback policy are not yet applied or verified on the device.
- Note: V1-4.9 defconfig itself enables ZRAM/ZSMALLOC but does not enable `CONFIG_ZRAM_WRITEBACK`; writeback is an explicit STRESS extension, not a copied V1-4.9 default.

### Thermal

- [x] Thermal framework, writable trips, user-space governor, low-limits governor, CPU/devfreq thermal and SDM845 thermal sensor support are enabled through the STRESS fragment/target config.
- [ ] Full beryllium thermal zone tables, trip points, mitigation tables and runtime policy comparison remain to be audited against the 5.4 DTS.
- Thermal default governor selection is experimental and must be checked with the active Android thermal service; it is not a claim that the device is protected by a userspace thermal daemon.

### I/O

- [x] MQ deadline scheduler is enabled through the STRESS config fragment.
- [x] `block/mq-deadline.c` read expiry is set to 50 ms and write expiry to 200 ms, rounded up to scheduler jiffies.
- [ ] Runtime scheduler selection on every relevant block device and the actual active values still need device-side verification.
- The 4.9 legacy deadline scheduler uses different code and defaults; it was not copied over the 5.4 MQ implementation.

## STRESS build workflow

- Workflow: `.github/workflows/synthink-stress-build.yml`
- Trigger: only this experiment branch (plus manual dispatch).
- Build matrix: separate NVT and FTS runners.
- Output: `out-stress`; concurrency cancellation disabled.
- Config fragment: `arch/arm64/configs/vendor/xiaomi/beryllium-stress.config`, merged by `compile.sh` through `SYNTHINK_CONFIG_FRAGMENT`.
- Artifacts are named separately for NVT and FTS and include ZIP checksums/logs.
- The standard baseline workflow is not the STRESS workflow.

## Collision / cleanup audit

- Removed the unused duplicate config fragment at `arch/arm64/configs/vendor/beryllium-stress.config`; the only active STRESS fragment is the Xiaomi beryllium path above.
- Retained earlier branch changes only where they map to the requested five tuning groups: schedutil, input boost, GPU initial level, ZRAM LZ4/writeback, thermal configuration and MQ-deadline.
- The branch does contain other historical commits; no bootanimation, display-panel, touchscreen, DT2W or blackscreen source is part of this tuning import. Keep these accepted baseline files out of future tuning commits.
- A malformed workflow edit was detected during the audit and replaced with a clean workflow definition. The repaired workflow still requires a fresh Actions run to prove both variants compile.

## Commit trail (selected)

- `c6deb24549140d3ad7d2e8a1200476c67a064e65` — KGSL idle timeout / thermal governor config.
- `e318ed5468fbfc7ffd7a2f425618fb3de0a67960` — schedutil ramp rates.
- `e8f6548cb9b7e34445d239b242046cb5ab0a18c6` — input boost duration and cluster frequencies.
- `5166ba428f` — GPU initial power level 4.
- `ab0640da4d` — ZRAM writeback support.
- `9b51bf6958` — ZRAM default compressor LZ4.
- `5bcac89c14` / `bfc6bff38a` — MQ-deadline read/write expiry.
- `587d3d4469` — consolidated target-compatible STRESS config fragment.
- `1abe5ac234` — connect the fragment to the isolated matrix workflow.
- `526a2e131d` — repair the isolated workflow definition.
- `bb71b9d8e7` — remove duplicate unused STRESS config fragment.

## Acceptance gate

A category is complete only after the resolved `.config`, built kernel/DTB, and device runtime values are verified. NVT and FTS must each build and boot separately. Compare boot stability, touch, DT2W, frame-time/stuttering, thermal behavior, battery and I/O against the accepted baseline. No STRESS ZIP is accepted merely because the workflow starts.


## Implemented port commits and remaining gaps (latest audit)

The following commits are present on this branch as separate, reviewable changes:

- `e318ed5468fbfc7ffd7a2f425618fb3de0a67960` — schedutil up/down rate limits: 1,000 µs / 10,000 µs.
- `e8f6548cb9b7e34445d239b242046cb5ab0a18c6` — input boost duration 80 ms and per-cluster input floors: CPUs 0-3 at 1,612,800 kHz; CPUs 4-7 at 1,766,400 kHz.
- `587d3d44690a12e4cb8f4e14ff0ce90d40b85dcc` — isolated config fragment for WALT/schedutil, KGSL, ZRAM, thermal, SDM845 bandwidth governors and mq-deadline.
- `9b51bf6958b55868348c85233d711aaf865d618a` — ZRAM default compressor set to LZ4.
- `ab0640da4dccb3600afcc4459bde265cd01a0511` — ZRAM writeback enabled in the STRESS defconfig.
- `5bcac89c147b1dbbde634ddff2d6f92bf52e6bde` — mq-deadline expiry set to 50 ms read / 200 ms write.
- `c6deb24549140d3ad7d2e8a1200476c67a064e65` — KGSL idle timeout 58 and thermal default alignment.
- `1ec5bfab07179c272181c4dd55b9888b09fa85c2` — baseline workflow restored byte-for-byte from `main`.

### Exact current implementation boundary

- CPU & Scheduler: schedutil ramp timings and input boost values above are in source. Wake-specific boost (120 ms and the requested per-cluster wake frequencies), screen-on 1,209.6 MHz floor/release, and explicit top-app/system_server/background placement are not yet implemented.
- GPU: target DTS initial power level is 4 and KGSL idle timeout is 58 ms. The existing eight-level Adreno table remains intact. Max active level 2, lowest active level 7, and Adrenoboost level 1 have not yet been implemented as a verified runtime policy.
- Memory: LZ4 default and ZRAM writeback support are enabled. Runtime backing-device setup and swappiness 60 are not yet implemented/verified.
- Thermal: the STRESS fragment enables the target's supported thermal governors, TSENS, CPU/devfreq thermal and Qualcomm thermal features. No source thermal-trip table has been wholesale replaced; target beryllium thermal DTS remains the safety source.
- I/O: mq-deadline source now uses 50/200 ms expiry; the STRESS fragment selects `CONFIG_MQ_IOSCHED_DEADLINE=y`.

### Build state

The retained workflow is `.github/workflows/synthink-stress-build.yml`, with NVT and FTS as separate matrix jobs, `out-stress`, a separate concurrency group, and cancellation disabled. The obsolete duplicate workflow was removed. The regular `.github/workflows/synthink-build.yml` currently matches `main` byte-for-byte.

The latest recorded STRESS push runs (including run #13) ended as failures with zero jobs reported by the Actions jobs endpoint. Therefore those attempts did not produce compiler logs or ZIP artifacts; they are not valid build results. Workflow dispatch/build execution must be made operational and verified before publishing artifacts.
