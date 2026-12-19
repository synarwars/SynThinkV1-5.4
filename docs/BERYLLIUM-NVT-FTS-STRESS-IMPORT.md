# Beryllium NVT & FTS STRESS — import and build record

## Isolation

- Repository: `synarwars/SynThinkV1-5.4`
- Branch: `experiment/beryllium-nvt-fts-stress`
- Reference: `synarwars/SynThinkV1-4.9/main`
- Reference tree commit: `db60078771fec9b58792bcab49c4429d0d58d64f`
- Device: POCO F1 / beryllium / Snapdragon 845
- Outputs: separate NVT and FTS STRESS ZIP artifacts.
- Build output: `out-stress`; separate concurrency group; `cancel-in-progress: false`.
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
- Not yet implemented: screen-on minimum frequency floor/release and explicit top-app/system_server/background CPU placement. Target 5.4 does not provide the V1.4.9 schedtune symbols/implementation under the same names; do not claim schedtune placement is active.

### GPU
- Target config has `CONFIG_QCOM_KGSL_IDLE_TIMEOUT=58`; Adreno-TZ is the selected governor.
- `arch/arm64/boot/dts/qcom/sdm845-gpu.dtsi` sets `qcom,initial-pwrlevel = <4>` (commit `5166ba428f`).
- KGSL bounds are set to `max_pwrlevel=2` and `min_pwrlevel=7`; wakeup maximum follows the max bound (commit `98fce900bfe2`). The target table's level 7 is the zero-frequency idle state.
- The target KGSL implementation is retained; V1.4.9 KGSL source is not copied over a different 5.4 API.
- Adrenoboost level 1 is not present in the V1.4.9 KGSL source audit and is not yet implemented in this target.

### Memory
- `drivers/block/zram/zram_drv.c`: default compressor changed to `lz4`; target already enables `CONFIG_CRYPTO_LZ4=y`.
- `arch/arm64/configs/vendor/synthink_defconfig`: `CONFIG_ZRAM_WRITEBACK=y`.
- ZSMALLOC and ZRAM were already enabled.
- Target `mm/vmscan.c` default `vm_swappiness` is 60.
- Writeback support is compiled in; runtime backing-device selection and writeback policy are not configured by this kernel change.

### Thermal
- Thermal framework, TSENS, CPU/devfreq thermal, QTI thermal and low-limits support are present in the target.
- Default thermal governor is aligned to V1.4.9 user-space default.
- Removed conflicting `THERMAL_DEFAULT_GOV_STEP_WISE` and `THERMAL_DEFAULT_GOV_USER_SPACE is not set` entries so the target defconfig has one intended default.
- Existing thermal trip tables and device-specific mitigation policy are retained; no 4.9 DTS/thermal table was blindly copied.

### I/O
- `block/mq-deadline.c`: read expiry = 50 ms; write expiry = 200 ms.
- `CONFIG_MQ_IOSCHED_DEADLINE=y` is retained in the target configuration/fragment.
- The target elevator default now prefers `mq-deadline` on multi-queue devices too, falling back to `none` only if mq-deadline is unavailable (commit `8e84c29392e3`).

## Build-system repair and safeguards

- `compile.sh` was restored from the clean `main` version, then only the isolated output-directory and config-fragment merge/check support were reapplied. This removes the broken duplicated/truncated script content previously present on the experiment branch.
- `.github/workflows/synthink-stress-build.yml` was rewritten as one valid NVT/FTS matrix workflow. Each matrix leg runs on its own runner and uploads its own artifact.
- Workflow checks the isolated output directory, config fragment, toolchain inputs and shell syntax before building.
- `compile.sh` fails if olddefconfig drops any required STRESS foundation: WALT, schedutil/default schedutil, KGSL timeout 58, ZRAM writeback, user-space thermal default, or MQ deadline.
- The regular `.github/workflows/synthink-build.yml` baseline workflow is not changed by this import.

## Commit ledger

- `e318ed5468fbfc7ffd7a2f425618fb3de0a67960` — schedutil ramp rates.
- `e8f6548cb9b7e34445d239b242046cb5ab0a18c6` — per-cluster input boost.
- `9b51bf6958b55868348c85233d711aaf865d618a` — ZRAM LZ4 default.
- `9b87623da3a1` — enable the configured per-cluster input boost defaults at init.
- `e5a3492cb4e8` — add 120 ms post-resume wake boost for both clusters.
- `98fce900bfe2` — enforce KGSL power-level bounds 2–7.
- `8e84c29392e3` — prefer mq-deadline on multi-queue devices.
- `b018bfd8dd9f` — force Kbuild to use the isolated `out-stress` output tree.
- `ab0640da4dccb3600afcc4459bde265cd01a0511` — ZRAM writeback enabled.
- `5bcac89c147b1dbbde634dd2ff2d6f92bf52e6bde` — initial MQ deadline 50/200 ms port.
- `bfc6bff38a` — round MQ deadline expiry values up to the requested millisecond duration for the configured HZ.
- `5166ba428f` — set SDM845 GPU initial power level to 4.
- `d6ba50e86d99f8542aa16227c79e624d33a0a422` — restore clean build script and reapply isolated output/fragment handling.
- `d43e01b04c74c51447e697348154cdf45373e9cb` — repair NVT/FTS STRESS workflow.
- `b04cfadf026b23284b46060f6c49903e1f54a982` — resolve conflicting thermal default entries.
- `7ec6d8068497cd1e1bad0610f7d9ac0a1f959171` — correct config-fragment note.
- `6f83003a8c50ee5fef8920c4944da62fa0ebf42d` — fail build if required config is dropped.

## Validation status

- [x] Isolated NVT/FTS build branch and output directory.
- [x] Separate NVT and FTS matrix jobs/artifacts.
- [x] CPU schedutil, input boost and post-resume wake boost changes recorded.
- [x] GPU initial level and KGSL 2–7 power-level window recorded.
- [x] Memory, thermal default and MQ-deadline 50/200 ms policy recorded.
- [x] Broken duplicated build script and malformed workflow repaired.
- [ ] CI build completed for NVT.
- [ ] CI build completed for FTS.
- [ ] ZIP integrity and SHA256 verified.
- [ ] Runtime testing on device: boot, touch, DT2W, GPU, thermal, memory pressure, I/O latency and frame-time/stutter.

Do not merge into `main` until both variants build and the device tests pass. Do not mark unimplemented wake boost, screen floors, task placement or GPU power-level controls as complete.
