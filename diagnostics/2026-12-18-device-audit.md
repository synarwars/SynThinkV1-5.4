# SynThinkV1 POCO F1 — Device Audit
Date: 2026-12-18
Repository: https://github.com/synarwars/SynThinkV1-5.4
Audited commit: c7f872c6e01019ef7c093c9536d0241a01c39928
GitHub Actions run: https://github.com/synarwars/SynThinkV1-5.4/actions/runs/50373921080
Build artifact: SynThinkV1-beryllium-build
Artifact SHA-256: e51e2456444d16ec621531714e302f3e412e35f3b7733b50c9c8e64e668c198c

## Verified by CI
- BakaSU v4.2.0-rc3 integration completed; build log reports Manual Hook and finds the expected hook symbols.
- Both `CONFIG_TOUCHSCREEN_NT36XXX_MI845=y` and `CONFIG_TOUCHSCREEN_FTS_MI=y` are enabled.
- NVT and FTS compatible strings are present in `beryllium-p0.dtsi`; the NVT node precedes FTS.
- Both touchscreen driver objects compiled.
- DSI/panel and Qualcomm KGSL sources compiled.
- Image.gz-dtb was generated and the AnyKernel ZIP passed `unzip -t`.
- GitHub Actions run 50373921080 completed successfully.

## Build warnings observed
- `fs/crypto/policy.c:658`: misleading indentation.
- `techpack/display/msm/dsi/dsi_display.c:6032`: unused label `vreg_fail`.
- Link warning: `embms_tm_multicast_recv` is a static EXPORT_SYMBOL.
These are not reported as fatal build errors in the successful run. They still need triage, especially the display warning, but warning presence alone does not prove it causes the black screen.

## Confirmed source-level risks
1. NVT and FTS both request reset GPIO32 and IRQ GPIO31 in the current device tree. Their drivers request these GPIOs as exclusive resources. They therefore cannot both own the same lines simultaneously. The device tree comment and node order indicate an intended probe-fallback arrangement: NVT probes first; if the NVT controller is absent, its failure path must release GPIOs so FTS can probe. Runtime logs must verify which controller actually binds and that failed-probe cleanup always releases both resources.
2. The device tree sets `qcom,dsi-default-panel = <&dsi_tianma_fhd_nt36672a_video>` while also describing the EBBG FT8719 panel. A fixed Tianma default may be wrong on a device with the EBBG panel. Confirm bootloader panel identity, selected DSI panel, panel ID/readback, reset sequence, regulators, backlight and DSI errors before changing panel selection.
3. CI compiles drivers and DTBs but cannot verify touch input, display illumination, bootanimation, Android boot completion, homescreen rendering, or frame pacing on physical hardware.
4. Bootanimation and homescreen symptoms can involve Android init, vendor services, SurfaceFlinger, launcher, firmware and userspace configuration in addition to the kernel. Device logs are required to separate these layers.

## Required runtime evidence
Run `tools/collect-device-logs.sh` from Termux after granting BakaSU root access. It creates a timestamped directory and one `.tar.gz` archive under `~/synthink-report/`. It does not clear log buffers or modify kernel/device settings.

The archive contains:
- Full `dmesg`, full `logcat -b all`, pstore/last_kmsg if readable.
- BakaSU root check, kernel cmdline, build properties and boot-completion/bootanimation properties.
- Interrupts, GPIO/pinctrl, I2C clients, input devices and getevent device capabilities.
- DRM/display, SurfaceFlinger, KGSL/GPU/devfreq, CPU scheduler/frequency, memory, thermal and storage snapshots.
- A searchable error index.

## Fix/validation gates
- Confirm the actual panel variant and select the matching DSI panel configuration without breaking the other supported variant.
- Make NVT/FTS probe fallback deterministic and leak-free; validate correct controller ID, IRQ ownership, reset sequencing, suspend/resume and double-tap wake on each panel variant. Do not attempt to drive both controllers on shared GPIOs simultaneously.
- Trace display regulator → reset → DSI PHY/controller → panel init/readback → backlight → DRM/SF; do not mask failures with arbitrary delays.
- Verify bootanim service exit and `sys.boot_completed=1`, then verify launcher/SurfaceFlinger stability and no Safe Mode dependency.
- Diagnose stutter from frame timelines, SurfaceFlinger, KGSL/devfreq, CPU frequency/scheduler, thermal throttling and I/O before changing governor or overclock policy.
- Final acceptance requires successful build plus on-device cold boot, warm reboot, display, touch, DT2W, home screen, bootanimation and sustained UI/game frame pacing tests.
