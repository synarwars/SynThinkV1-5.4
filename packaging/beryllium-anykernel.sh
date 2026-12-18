### AnyKernel3 Ramdisk Mod Script
## SynThinkV1 - POCO F1 (beryllium)
## Based on osm0sis AnyKernel3

properties() { '
kernel.string=SynThinkV1 by @synarwars
do.devicecheck=1
do.modules=0
do.systemless=1
do.cleanup=1
do.cleanuponabort=0
device.name1=beryllium
device.name2=PocoF1
device.name3=
device.name4=
device.name5=
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; }

# POCO F1 uses a single boot partition (A-only).
BLOCK=/dev/block/bootdevice/by-name/boot;
IS_SLOT_DEVICE=0;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;

. tools/ak3-core.sh;

ui_print "Installing SynThinkV1 for POCO F1 (beryllium)";
dump_boot;
write_boot;
