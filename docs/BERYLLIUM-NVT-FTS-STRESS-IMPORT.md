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

**Import is pending:** the reference repository could not be read through the connected GitHub access during branch setup (repository content requests returned 404 and repository code search returned no matches). No V1-4.9 source has been copied, and no tuning values are claimed to be active yet. Do not substitute guessed values or upstream defaults.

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
