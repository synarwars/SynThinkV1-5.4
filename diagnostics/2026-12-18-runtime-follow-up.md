# SynThinkV1 runtime follow-up — 2026-12-18

## Device evidence
- The running kernel reports `5.4.302-SynThinkV1-SynThinkV1` on beryllium MP v2.1 / Android 13.
- NVT successfully probes and owns I2C client `3-0062`.
- FTS client `3-0038` cannot claim GPIO31 because it is already requested by NVT. These two controllers share reset GPIO32 and IRQ GPIO31; they are alternate hardware implementations, not two controllers that can be driven concurrently on one board.
- FTS also reported that the `pmx_ts_release` pinctrl state was absent. The FTS driver looked up this state but silently continued with a null state, weakening its cleanup path.
- The display snapshot shows `panel_power_state=0`, `panel0-backlight/brightness=307`, but `panel0-backlight/actual_brightness=0`. A second backlight class node reports actual brightness 307. This is evidence of a backlight state mismatch, not proof of a specific DSI panel fault.
- `bootanim` was stopped at snapshot time while SurfaceFlinger and HWC were running. HWC repeatedly received SELinux `map` denials on `bootanim_system_prop`. The denial is an Android policy/vendor integration issue; it must not be "fixed" by making SELinux permissive.
- KGSL reports Adreno 630 and 4% GPU busy in the snapshot; no GPU hang is established.

## Changes in this commit
- Add an explicit FTS `pmx_ts_release` pinctrl state that places GPIO31/32 into input / no-bias state after FTS releases its GPIOs.
- Wire the new release state into the FTS device-tree node.
- Make the FTS probe fail cleanly if its required release state is absent, instead of logging an error and silently continuing.
- Add CI assertions so the release state cannot disappear unnoticed.

## Important limits / remaining work
- The current physical device is confirmed to bind NVT. FTS is not expected to bind simultaneously while NVT owns the shared GPIO lines. FTS support remains compiled, but a separate FTS hardware profile must only be selected on a device that actually has the FocalTech controller.
- This commit does not claim to fix the black screen. The observed HWC SELinux denial is outside this kernel repository's policy sources. The backlight mismatch and DSI/panel power path still need to be traced against the exact panel variant and Android vendor stack before changing panel defaults or power sequencing.
- CI can validate compilation and DT syntax, but only device testing can confirm visible bootanimation, panel illumination, touch, DT2W and suspend/resume.
