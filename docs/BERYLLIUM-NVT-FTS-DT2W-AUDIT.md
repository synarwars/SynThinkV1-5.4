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

## Status requested for tracking

| Item | Status |
|---|---|
| Bootanimation | Done |
| Blackscreen | Done |
| DT2W NVT | Not fixed |
| DT2W FTS | Not fixed |
| Stuttering | Not fixed |
| Other components | Not fixed |

## Next implementation gates

1. NVT: port only the relevant, verified NVT changes from the two authorized references into `nt36xxx_los`, not the inactive `nt36xxx` path.
2. FTS: port only the verified FTS changes from SynThink-5.4 Actions #203 and preserve the existing DRM suspend/resume workqueue behavior.
3. DSI panel hold: prove panel pointer lifetime/registration and teardown before using any shared panel helper.
4. Build both variants independently, then inspect the actual device logs for NVT and FTS probe, input registration, gesture enable, IRQ/wakeup, and resume. CI success alone is not hardware validation.
