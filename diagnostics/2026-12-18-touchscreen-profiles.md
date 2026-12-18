# SynThinkV1 touchscreen split profiles

The Beryllium NVT and FocalTech controllers share GPIO31 (IRQ) and GPIO32 (reset) in the current device tree. They must not both be enabled in one DTB.

The build now creates two independent AnyKernel packages from the same kernel source and defconfig:

- `SynThinkV1-NVT-OC805.zip`: Novatek node enabled; FocalTech node disabled.
- `SynThinkV1-FTS-OC805.zip`: FocalTech node enabled; Novatek node disabled.

Both touchscreen drivers remain built into the kernel. The selected DTB profile determines which controller is probed. The FTS profile uses a uniquely labelled GPIO31/32 release pinctrl state; this avoids colliding with the generic `ts_release` label in Qualcomm SDM845 DTSI, which describes different GPIOs.

The CI workflow builds each profile sequentially, regenerating the Beryllium DTBs between profiles, then verifies both recovery ZIPs. Install only the package matching the physical touchscreen controller fitted to the phone. These are separate hardware profiles, not two drivers intended to operate concurrently.

Display/bootanimation black-screen investigation remains separate and is not claimed fixed by this touchscreen split.
