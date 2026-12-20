# Beryllium NVT & FTS STRESS — import and build record

## Isolation

- Repository: `synarwars/SynThinkV1-5.4`
- Branch: `experiment/beryllium-nvt-fts-stress`
- Reference: `synarwars/SynThinkV1-4.9/main`
- Reference tree commit: `db60078771fec9b58792bcab49c4429d0d58d64f`
- Device: POCO F1 / beryllium / Snapdragon 845
- Expected outputs: separate NVT and FTS STRESS ZIP artifacts; flash readiness requires both CI legs to pass and device-side validation.
- Build output: `out-stress`; a separate concurrency group scoped to this STRESS branch cancels only superseded STRESS runs; the baseline `main` workflow is in a different group and is unaffected.
- The accepted `main` branch and baseline boot/display/touch/DT2W changes are not modified by this branch.

## Source audit

The reference V1.4.9 uses `arch/arm64/configs/beryllium_defconfig`. The target 5.4 build uses `arch/arm64/configs/vendor/synthink_defconfig` plus Xiaomi/SDM845 fragments. Files were compared by subsystem; no 4.9 driver file was wholesale substituted into 5.4.

Reference facts:
- CPU: V1.4.9 enables WALT, schedtune/cgroup schedtune, schedutil and CPU_BOOST. It contains `drivers/cpufreq/cpu_input_boost.c`, but the reference beryllium defconfig does not enable `CONFIG_CPU_INPUT_BOOST`; its Kconfig defaults leave boost frequencies at zero.
- GPU: V1.4.9 contains KGSL power-control/power-scaling and SDM845 GPU DTS. The source DTS default power level/idle timeout are not identical to the requested stress values. No `adrenoboost` implementation was found by the source audit.
- Memory: V1.4.9 enables ZRAM and ZSMALLOC; its ZRAM Kconfig supports writeback, but the reference defconfig does not enable writeback.
- Thermal: V1.4.9 selects the user-space thermal governor by default and enables step-wise/low-limits governors, CPU/devfreq thermal, TSENS and QTI thermal support.
- I/O: V1.4.9 contains legacy `deadline-iosched.c` with defaults `HZ/2` and `5*HZ`; target 5.4 uses `mq-deadline`. The target-compatible expiry values are applied in the target driver rather than copying the legacy file.

## Applied target-native changes

### CPU & Scheduler
- `kernel/sched/cpufreq_schedutil.c`: schedutil up-rate limit = 1000 µs; down-rate limit = 10000 µs (10 ms).
- `kernel/sched/walt/cpu-boost.c`: default input boost duration = 80 ms.
- Per-CPU input boost defaults: CPUs 0–3 = 1612800 kHz; CPUs 4–7 = 1766400 kHz. Values are subject to each cpufreq policy's limits.
- Input boost is enabled at initialization; previously the defaults were populated but the event handler remained disabled until a sysfs write.
- Post-resume wake boost is implemented for 120 ms: LITTLE CPUs 0–3 = 1612800 kHz; BIG CPUs 4–7 = 2016000 kHz. The boost uses PM_POST_SUSPEND and combines with input floors through the existing freq-QoS request.
- WALT and schedutil were already enabled in the target configuration.
- `packaging/stress-profile/service.sh` does not force a CPU minimum-frequency floor. It reapplies schedutil rate limits, RTG boost, input/wake boost values, top-app placement on CPUs 4–7, background/system-background placement on CPUs 0–3, and selected `system_server` UI/input thread affinity every 5 seconds.
- These runtime controls are implemented in the bundled root module but still need device-side confirmation. Screen-state detection, cpuset paths and `taskset` availability depend on the active Android userspace.
- UI/input placement correction: the service no longer pins every `system_server` thread. It moves only `android.ui`, `InputDispatcher`, `InputReader`, `android.display` and `android.anim` TIDs into `/dev/cpuset/top-app/tasks` before applying affinity `0xf0` (CPUs 4–7). This avoids trying to use `taskset` to escape the `foreground` cpuset mask; background/worker threads such as `android.bg` are left in their framework-selected groups. The target `top-app/cpus` remains 4–7 and background/system-background remain 0–3. Runtime success and whether the ROM/framework later reassigns these TIDs still require device-side verification.
- Target 5.4 does not provide the V1.4.9 schedtune symbols/implementation under the same names; the cpuset/taskset mapping above is the target-native experiment, not a claim that schedtune itself is active.

### GPU
- Target config has `CONFIG_QCOM_KGSL_IDLE_TIMEOUT=58`; Adreno-TZ is the selected governor.
- Current `arch/arm64/boot/dts/qcom/sdm845-gpu.dtsi` sets `qcom,initial-pwrlevel = <5>`.
- Current KGSL initialization sets `max_pwrlevel=0` and `min_pwrlevel=num_pwrlevels-2`; the runtime module derives the lowest active level from the `num_pwrlevels` sysfs value. The zero-frequency idle sentinel is excluded from the exposed count.
- The target KGSL implementation is retained; V1.4.9 KGSL source is not copied over a different 5.4 API.
- The runtime module writes AdrenoBoost level 1 only if an `adrenoboost` sysfs node exists. Neither V1.4.9 nor target 5.4 KGSL exposes a confirmed implementation, so this remains unsupported unless that node is present at runtime.

### Memory
- `drivers/block/zram/zram_drv.c`: default compressor changed to `lz4`; target already enables `CONFIG_CRYPTO_LZ4=y`.
- `arch/arm64/configs/vendor/synthink_defconfig`: `CONFIG_ZRAM_WRITEBACK=y`.
- ZSMALLOC and ZRAM were already enabled.
- Target `mm/vmscan.c` default `vm_swappiness` is 60.
- `packaging/stress-profile/post-fs-data.sh` and `service.sh` explicitly set swappiness to 8. The post-fs-data script only attempts LZ4 selection before zram initialization; the kernel's default compressor is already LZ4.
- Writeback support is compiled in; no backing device is assigned, to avoid selecting an arbitrary partition. Runtime writeback policy remains device-specific.

### Thermal
- Thermal framework, TSENS, CPU/devfreq thermal, QTI thermal and low-limits support are present in the target.
- Default thermal governor is aligned to V1.4.9 user-space default.
- Removed conflicting `THERMAL_DEFAULT_GOV_STEP_WISE` and `THERMAL_DEFAULT_GOV_USER_SPACE is not set` entries so the target defconfig has one intended default.
- Existing thermal trip tables and device-specific mitigation policy are retained; no 4.9 DTS/thermal table was blindly copied.

### I/O
- `block/mq-deadline.c`: read expiry = 50 ms; write expiry = 200 ms.
- `CONFIG_MQ_IOSCHED_DEADLINE=y` is retained in the target configuration/fragment.
- The target elevator default now prefers `mq-deadline` on multi-queue devices too, falling back to `none` only if mq-deadline is unavailable (commit `8e84c29392e3`).
- `packaging/stress-profile/service.sh` reapplies the scheduler and 50/200 ms values when the corresponding sysfs nodes exist; device-side confirmation is still pending.

## Touch / DT2W status

- NVT enters firmware wake-gesture mode and enables IRQ wake; the Beryllium DRM notifier takes explicit `vddio`, `lab`, and `ibb` regulator references while DT2W is armed, and the DSI panel skips normal regulator-off/reset-low actions until unblank.
- The device log still reports NVT `gesture_id 31` with `func_type=255` and `func_id=255`. The source parser uses `DATA_PROTOCOL=30` and rejects IDs above 30. The Akedore reference uses the same parser, so changing the limit without a firmware packet specification would be unsafe. This remains an unresolved firmware/protocol issue, not a confirmed fix.
- FTS uses its gesture suspend path and toggles the DSI panel hold flag when gesture mode is enabled. FTS has not yet been tested on the device.
- `system_suspend` sysfs wakeup-directory AVC denials were observed, but no evidence yet links them causally to the NVT DT2W failure.
## Build-system repair and safeguards

- `compile.sh` was restored from the clean `main` version, then only the isolated output-directory and config-fragment merge/check support were reapplied. This removes the broken duplicated/truncated script content previously present on the experiment branch.
- `.github/workflows/synthink-stress-build.yml` was rewritten as one valid NVT/FTS matrix workflow. Each matrix leg runs on its own runner and uploads its own artifact.
- Workflow checks the isolated output directory, config fragment, toolchain inputs and shell syntax before building.
- `compile.sh` fails if olddefconfig drops any required STRESS foundation: WALT, schedutil/default schedutil, KGSL timeout 58, ZRAM writeback, user-space thermal default, or MQ deadline.
- `compile.sh` also bundles `packaging/stress-profile/` into each NVT/FTS ZIP. The AnyKernel installer copies it to the separate `/data/adb/modules/synthink-stress-profile` module ID when `/data/adb/modules` exists; it does not overwrite unrelated modules.
- The regular `.github/workflows/synthink-build.yml` is restricted to `main`; this branch is built by `.github/workflows/synthink-stress-build.yml`, including touchscreen, Beryllium DTS and display-panel paths.

## Commit ledger

- `e318ed5468fbfc7ffd7a2f425618fb3de0a67960` — schedutil ramp rates.
- `e8f6548cb9b7e34445d239b242046cb5ab0a18c6` — per-cluster input boost.
- `9b51bf6958b55868348c85233d711aaf865d618a` — ZRAM LZ4 default.
- `9b87623da3a1` — enable the configured per-cluster input boost defaults at init.
- `e5a3492cb4e8` — add 120 ms post-resume wake boost for both clusters.
- Current KGSL bounds are `max_pwrlevel=0` and `min_pwrlevel=num_pwrlevels-2` (see current source; older 2–7 note superseded).
- `8e84c29392e3` — prefer mq-deadline on multi-queue devices.
- `b018bfd8dd9f` — force Kbuild to use the isolated `out-stress` output tree.
- `ab0640da4dccb3600afcc4459bde265cd01a0511` — ZRAM writeback enabled.
- `5bcac89c147b1dbbde634dd2ff2d6f92bf52e6bde` — initial MQ deadline 50/200 ms port.
- `bfc6bff38a` — round MQ deadline expiry values up to the requested millisecond duration for the configured HZ.
- Current SDM845 GPU initial power level is 5 (the older level-4 ledger entry is superseded).
- `d6ba50e86d99f8542aa16227c79e624d33a0a422` — restore clean build script and reapply isolated output/fragment handling.
- `d43e01b04c74c51447e697348154cdf45373e9cb` — repair NVT/FTS STRESS workflow.
- `b04cfadf026b23284b46060f6c49903e1f54a982` — resolve conflicting thermal default entries.
- `7ec6d8068497cd1e1bad0610f7d9ac0a1f959171` — correct config-fragment note.
- `6f83003a8c50ee5fef8920c4944da62fa0ebf42d` — fail build if required config is dropped.
- `2193820c696b6ed5606c8081987bfb08f2f32573` — install the isolated STRESS runtime module from AnyKernel.
- `c595b780ef31a46fb614c6baadb4561e36a50708` — bundle runtime module in the NVT/FTS ZIPs.
- `256a207261df5a65b7350a9583f907022d4eac3a` — trigger the STRESS workflow when packaging changes.
- `f1f68481a016df3666451f41bf2d685385ba8219` — preserve thermal caps and KGSL idle sentinel in runtime application.
- `2b2832b099f03297d7366ff469e863cfeacf103d` — validate mq-deadline source path and shell syntax in CI.

## Validation status

- [x] Isolated NVT/FTS build branch and output directory.
- [x] Separate NVT and FTS matrix jobs/artifacts.
- [x] CPU schedutil, input boost and post-resume wake boost changes recorded.
- [x] GPU initial level and KGSL 2–7 power-level window recorded.
- [x] Memory, thermal default and MQ-deadline 50/200 ms policy recorded.
- [x] Runtime profile module added and bundled into both STRESS ZIPs (device-side behavior not yet verified).
- [x] Broken duplicated build script and malformed workflow repaired.
- [ ] CI build completed for NVT.
- [ ] CI build completed for FTS.
- [ ] ZIP integrity and SHA256 verified.
- [ ] Runtime testing on device: boot, touch, DT2W, CPU floor/placement, wake boost, GPU, thermal, memory pressure, I/O latency and frame-time/stutter.

Do not merge into `main` until both variants build and the device tests pass. Do not mark unimplemented wake boost, screen floors, task placement or GPU power-level controls as complete.
