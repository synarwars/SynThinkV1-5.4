#!/data/data/com.termux/files/usr/bin/bash
# SynThinkV1 POCO F1 full device diagnostic collector
# Collects logs without clearing log buffers or changing device settings.
set -u

STAMP="$(date +%Y%m%d-%H%M%S)"
ROOT="$HOME/synthink-report"
OUT="$ROOT/SynThink-Full-$STAMP"
mkdir -p "$OUT"

section() {
  printf '\n===== %s =====\n' "$1"
}

run_root() {
  local name="$1"
  local command="$2"
  {
    section "$name"
    su -c "$command"
  } >"$OUT/$name.txt" 2>&1 || true
}

run_user() {
  local name="$1"
  shift
  {
    section "$name"
    "$@"
  } >"$OUT/$name.txt" 2>&1 || true
}

{
  section "COLLECTION"
  echo "Date: $(date -Is 2>/dev/null || date)"
  echo "Device: $(getprop ro.product.device)"
  echo "Android: $(getprop ro.build.version.release)"
  echo "Kernel: $(uname -a)"
  echo "Collector: SynThinkV1 full device audit"
  echo "Logs are read-only; no log buffers are cleared."
  echo
  echo "===== ROOT CHECK ====="
  command -v su || true
  su -c 'id; getenforce 2>/dev/null; echo BAKASU_ROOT_OK' 2>&1 || true
} >"$OUT/00-summary.txt"

run_root "01-device-properties" 'getprop; echo; cat /proc/cmdline; echo; cat /proc/version; echo; cat /proc/bootconfig 2>/dev/null'
run_root "02-kernel-dmesg" 'dmesg'
run_root "03-kernel-last-kmsg" 'cat /proc/last_kmsg 2>/dev/null; echo; ls -la /sys/fs/pstore 2>/dev/null; for f in /sys/fs/pstore/*; do [ -f "$f" ] && { echo "===== $f ====="; cat "$f"; }; done'
run_root "04-logcat-all" 'logcat -b all -d -v threadtime'
run_root "05-interrupts-gpio" 'cat /proc/interrupts; echo; cat /sys/kernel/debug/gpio 2>/dev/null; echo; cat /sys/kernel/debug/pinctrl/*/pinmux-pins 2>/dev/null'
run_root "06-input-devices" 'cat /proc/bus/input/devices; echo; getevent -lp 2>&1; echo; dumpsys input 2>&1'
run_root "07-i2c-touch-probe" 'for f in /sys/bus/i2c/devices/*/name; do [ -f "$f" ] && { echo "===== $f ====="; cat "$f"; }; done; echo; for d in /sys/bus/i2c/devices/*-0038 /sys/bus/i2c/devices/*-0062; do [ -e "$d" ] && ls -la "$d"; done'
run_root "08-display-panel-drm" 'getprop | grep -iE "panel|display|mdss|dsi|bootanim"; echo; ls -la /sys/class/drm 2>&1; echo; find /sys/class/drm -maxdepth 3 -type f 2>/dev/null'
run_root "09-kgsl-gpu-devfreq" 'for d in /sys/class/kgsl/kgsl-3d0 /sys/class/devfreq/*gpu* /sys/class/devfreq/*kgsl*; do [ -e "$d" ] && { echo "===== $d ====="; ls -la "$d"; for f in "$d"/gpuclk "$d"/max_gpuclk "$d"/gpu_busy_percentage "$d"/cur_freq "$d"/available_frequencies "$d"/governor "$d"/min_freq "$d"/max_freq "$d"/trans_stat; do [ -f "$f" ] && { echo "--- $f"; cat "$f"; }; done; }; done'
run_root "10-cpu-scheduler-memory" 'cat /proc/cpuinfo; echo; cat /proc/meminfo; echo; cat /proc/loadavg; echo; cat /proc/stat; echo; for f in /sys/devices/system/cpu/cpufreq/policy*/scaling_governor /sys/devices/system/cpu/cpufreq/policy*/scaling_cur_freq /sys/devices/system/cpu/cpufreq/policy*/scaling_min_freq /sys/devices/system/cpu/cpufreq/policy*/scaling_max_freq; do [ -f "$f" ] && { echo "--- $f"; cat "$f"; }; done'
run_root "11-boot-home-services" 'getprop init.svc.bootanim; getprop sys.boot_completed; getprop dev.bootcomplete; getprop service.bootanim.exit; echo; ps -A; echo; dumpsys activity activities; echo; dumpsys window displays; echo; dumpsys power'
run_root "12-surfaceflinger-gfx" 'dumpsys SurfaceFlinger; echo; dumpsys gfxinfo; echo; dumpsys display'
run_root "13-thermal-power" 'dumpsys thermalservice; echo; dumpsys battery; echo; for f in /sys/class/thermal/thermal_zone*/type /sys/class/thermal/thermal_zone*/temp; do [ -f "$f" ] && { echo "--- $f"; cat "$f"; }; done'
run_root "14-storage-io" 'df -h; echo; cat /proc/diskstats; echo; cat /proc/mounts'
run_root "15-debugfs-display" 'for f in /sys/kernel/debug/dri/*/state /sys/kernel/debug/dri/*/summary /sys/kernel/debug/kgsl/kgsl-3d0/gpuclk /sys/kernel/debug/kgsl/kgsl-3d0/queues; do [ -f "$f" ] && { echo "===== $f ====="; cat "$f"; }; done'

{
  section "QUICK ERROR INDEX"
  grep -inE 'FATAL EXCEPTION|Fatal signal|SIGSEGV|BUG:|Oops:|panic|failed|error|timeout|dequeueBuffer|underflow|underrun|panel|dsi|mdss|kgsl|gpu fault|novatek|nvt|focaltech|fts|touch' "$OUT/02-kernel-dmesg.txt" "$OUT/04-logcat-all.txt" 2>/dev/null | tail -n 2500 || true
} >"$OUT/16-error-index.txt"

ARCHIVE="$ROOT/SynThink-Full-$STAMP.tar.gz"
tar -czf "$ARCHIVE" -C "$ROOT" "$(basename "$OUT")"
echo
echo "REPORT_DIR=$OUT"
echo "REPORT_ARCHIVE=$ARCHIVE"
echo "ARCHIVE_SIZE=$(du -h "$ARCHIVE" | awk '{print $1}')"
echo "ROOT_STATUS=$(su -c id 2>&1 | head -n 1)"
