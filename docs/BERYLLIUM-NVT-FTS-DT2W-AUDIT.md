# Beryllium NVT / FTS DT2W audit

Scope: NVT and FTS touchscreen DT2W only. This note records source-level findings; it does not claim that physical-device DT2W has been fixed.

## Reference baseline

- Reference workflow: [SynThink-5.4 Actions run #203](https://github.com/synarwars/SynThink-5.4/actions/runs/49801762133)
- NVT job: `153435467210`
- FTS job: `153435467656`
- NVT reference sources: `umrsrn1318/akedore-neo` and SynThink-5.4 run #203.
- FTS reference source: SynThink-5.4 run #203 only. Do not import FTS changes from Akedore.

## Current target-source findings

### NVT

Active target driver path is:

`drivers/input/touchscreen/nt36xxx_los/nt36xxx.c`

The file currently has the DSI DT2W bridge declaration disabled:

```c
#if 0 // TODO: add doubleclick
extern void dsi_panel_doubleclick_enable(bool on);
#endif
```

The driver registers `nvt_drm_notifier_callback` when `CONFIG_DRM_PANEL` is enabled. Therefore, editing `drivers/input/touchscreen/nt36xxx/nt36xxx.c` is not a valid substitute for changing the active `nt36xxx_los` implementation.

### FTS

Active target driver path:

`drivers/input/touchscreen/focaltech_touch_mi/focaltech_core.c`

Its current DRM notifier routes display blank/unblank events to the FTS suspend/resume work. Any panel-hold change must preserve this existing workqueue flow and be guarded by the actual FTS gesture state. Do not assume a successful CI job proves the FTS controller accepts touch or wakes the physical panel.

### DSI bridge risk

The target DSI panel structure has no verified, live panel registration for the previously proposed global DT2W panel pointer. A helper that only writes through an unassigned global pointer is a no-op. Do not merge that implementation as a fix.

## Reference fixes to carry into this repository

- **SynThink-5.4 Actions #203:** reference implementation for the NVT and FTS DT2W paths. The run has two independent jobs, `build (NVT)` and `build (FTS)`; the target workflow is now changed to the same separate NVT/FTS CI matrix rather than building both variants into one job/artifact.
- **Akedore Beryllium:** reference for the FTS touch/input recovery issue (FTS controller could not register/respond to touch) and the Beryllium DSI panel-hold sequence. Akedore is not the source of FTS driver changes; FTS driver changes remain sourced from SynThink-5.4 #203.
- The two variants must stay isolated at DTS selection and packaging. A successful compile/archive check is not proof that the physical panel accepts touch or that DT2W wakes the screen.

## Repository status

| Item | Status | Notes |
|---|---|---|
| Bootanimation | Done | Preserve; do not modify in NVT/FTS work. |
| Blackscreen | Done | Preserve; do not modify display/boot path in NVT/FTS work. |
| NVT implementation | Source changes committed; CI pending | Ported the #203 NVT panel-hold calls into the active `nt36xxx_los` DRM early-blank path and connected the DSI panel hold hook. |
| FTS implementation | Source changes committed; CI pending | Ported early-blank suspend ordering, gesture-state accessor, and DSI panel hold into `focaltech_touch_mi`; optional AVDD handling remains isolated to FTS. |
| DT2W NVT | CI pending; not device-verified | Panel hold and IRQ wake source changes are in source; still requires a real device test. |
| DT2W FTS | CI pending; not device-verified | Early-blank gesture suspend and panel hold are in source; still requires a real device test. |
| Stuttering | Not fixed | Out of scope for this NVT/FTS implementation pass. |
| Other components | Not fixed / not in scope | Do not add unrelated changes. |

## Build separation

- Workflow: `.github/workflows/synthink-build.yml`
- Matrix: `NVT` and `FTS`, each on its own runner/build job.
- NVT job runs only `./compile.sh --touch-nvt --dirty` and verifies only the NVT ZIP.
- FTS job runs only `./compile.sh --touch-fts --dirty` and verifies only the FTS ZIP.
- Artifacts are named separately per variant; no combined NVT+FTS ZIP is produced by this workflow.

## Next implementation gates

1. NVT: port only the relevant, verified NVT changes from the two authorized references into `nt36xxx_los`, not the inactive `nt36xxx` path.
2. FTS: port only the verified FTS changes from SynThink-5.4 Actions #203 and preserve the existing DRM suspend/resume workqueue behavior.
3. DSI panel hold: prove panel pointer lifetime/registration and teardown before using any shared panel helper.
4. Build both variants independently, then inspect the actual device logs for NVT and FTS probe, input registration, gesture enable, IRQ/wakeup, and resume. CI success alone is not hardware validation.

## Latest source implementation (2026-12-19)

- Added `tddi_doubleclick_flag` to the DSI panel state and exported `dsi_panel_doubleclick_enable()`; the panel pointer is registered/cleared with panel lifecycle.
- DSI power-on/off regulator handling and reset-low handling now honor the DT2W hold flag.
- NVT's previously disabled panel-hold calls are enabled around the DRM early-blank suspend / unblank resume path.
- FTS now suspends on `DRM_EARLY_EVENT_BLANK`, arms panel hold only when FTS gesture mode is enabled, and releases the hold on unblank before scheduling resume.
- These changes are committed on `docs/beryllium-nvt-fts-status`. Run `50425016504` has independent `build (NVT)` and `build (FTS)` jobs queued. Do not mark DT2W fixed until both CI builds pass and each physical panel is tested.


## Baseline and repeatable workflow (2026-12-19)

- **DT2W + touch baseline:** GitHub Actions run **#60** in this repository, identified by the user as the accepted baseline. Keep its NVT/FTS source and build behavior as the reference; do not overwrite it while working on stuttering.
- **Accepted device status:** Bootanimation = done; blackscreen = done; DT2W = done (NVT and FTS, per user's confirmation).
- **Stuttering:** the only active issue in the next pass. Do not reopen completed boot/display/touch work unless a regression is demonstrated.

### Required method for every subsequent kernel fix

1. Start from the current target branch and inspect the exact active source paths and current config. Never assume a path or copy a whole external tree.
2. Use only the explicitly authorized reference run/source for the relevant subsystem. Record the exact run, job, commit, and files used before porting.
3. Diagnose the reported symptom from source, build output, and device evidence. Separate confirmed findings from hypotheses; do not present a compile pass as proof of runtime behavior.
4. Make the smallest isolated patch. Do not mix unrelated subsystems or alter completed bootanimation, blackscreen, NVT, or FTS baseline paths.
5. Build each affected variant independently (NVT and FTS remain separate where applicable); inspect the actual failing step/log, correct it, and rerun. Do not report a build as successful until the run and artifacts confirm it.
6. Preserve a short audit entry with: symptom, root cause/evidence, files changed, reference provenance, commit/run links, build result, and device-validation status.
7. For stuttering specifically, inspect and measure CPU scheduling/CPUFreq, GPU KGSL/devfreq, memory reclaim/LMK, and interconnect/bus bandwidth before changing tunables. Do not apply blanket overclocking, force-performance governors, or speculative scheduler patches. Isolate one cause/change at a time and compare repeatable before/after frame-time evidence.
8. Keep a running status table. A completed item stays completed; do not make the user repeat prior logs or decisions already recorded here.
