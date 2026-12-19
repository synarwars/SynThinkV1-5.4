#!/system/bin/sh
MODDIR=${0%/*}
LOG=/data/adb/synthink-stress-profile.log

log() {
    echo "[post-fs-data] $*" >> "$LOG"
}

# Keep the requested VM policy explicit. Kernel default is also 60.
if [ -w /proc/sys/vm/swappiness ]; then
    echo 60 > /proc/sys/vm/swappiness 2>/dev/null && log "vm.swappiness=60"
fi

# The kernel's zram default compressor is LZ4. Only attempt a sysfs write
# before zram has been initialized; never reset an active zram device.
for zram in /sys/block/zram*; do
    [ -d "$zram" ] || continue
    [ -r "$zram/disksize" ] || continue
    [ -w "$zram/comp_algorithm" ] || continue
    size=$(cat "$zram/disksize" 2>/dev/null)
    if [ "$size" = "0" ]; then
        echo lz4 > "$zram/comp_algorithm" 2>/dev/null && log "$(basename "$zram") compressor=lz4"
    fi
done

# ZRAM_WRITEBACK support is compiled in. No backing device is assigned here:
# assigning an arbitrary block device would be unsafe.
exit 0
