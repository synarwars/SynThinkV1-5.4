#!/system/bin/sh
MODDIR=${0%/*}
LOG=/data/adb/synthink-stress-profile.log

log() {
    echo "[service] $*" >> "$LOG"
}

write_node() {
    node="$1"
    value="$2"
    [ -w "$node" ] || return 1
    current=$(cat "$node" 2>/dev/null)
    [ "$current" = "$value" ] && return 0
    printf '%s\\n' "$value" > "$node" 2>/dev/null
}

apply_cpu_governor() {
    for policy in /sys/devices/system/cpu/cpufreq/policy*; do
        [ -d "$policy" ] || continue
        write_node "$policy/scaling_governor" schedutil
        write_node "$policy/schedutil/up_rate_limit_us" 1000
        write_node "$policy/schedutil/down_rate_limit_us" 10000
        write_node "$policy/up_rate_limit_us" 1000
        write_node "$policy/down_rate_limit_us" 10000
    done

    # WALT RTG tasks (top-app) request the BIG policy's actual maximum.
    big_policy=/sys/devices/system/cpu/cpufreq/policy4
    if [ -r "$big_policy/cpuinfo_max_freq" ]; then
        top_app_max=$(cat "$big_policy/cpuinfo_max_freq" 2>/dev/null)
        case "$top_app_max" in
            ''|*[!0-9]*) ;;
            *) write_node "$big_policy/schedutil/rtg_boost_freq" "$top_app_max" ;;
        esac
    fi

    boost=/sys/devices/system/cpu/cpu_boost
    write_node "$boost/input_boost_ms" 80
    write_node "$boost/input_boost_freq" "0:1612800 1:1612800 2:1612800 3:1612800 4:1766400 5:1766400 6:1766400 7:1766400"
    write_node "$boost/wake_boost_ms" 120
}

apply_gpu() {
    gpu=/sys/class/kgsl/kgsl-3d0
    [ -d "$gpu" ] || return
    # Keep the full active range exposed by the selected GPU power table.
    # num_pwrlevels excludes the zero-frequency idle sentinel in this KGSL tree.
    write_node "$gpu/max_pwrlevel" 0
    if [ -r "$gpu/num_pwrlevels" ]; then
        num_levels=$(cat "$gpu/num_pwrlevels" 2>/dev/null)
        case "$num_levels" in
            ''|*[!0-9]*) ;;
            *)
                if [ "$num_levels" -gt 1 ]; then
                    lowest_active=$((num_levels - 1))
                    write_node "$gpu/min_pwrlevel" "$lowest_active"
                fi
                ;;
        esac
    fi
    write_node "$gpu/bus_split" 0
    write_node "$gpu/devfreq/governor" msm-adreno-tz
    write_node "$gpu/idle_timeout" 58
    if [ -w "$gpu/adrenoboost" ]; then
        write_node "$gpu/adrenoboost" 1
    fi
}

apply_memory() {
    write_node /proc/sys/vm/swappiness 8
}

apply_io() {
    for queue in /sys/block/*/queue; do
        [ -d "$queue" ] || continue
        scheduler="$queue/scheduler"
        if [ -r "$scheduler" ]; then
            available=$(cat "$scheduler" 2>/dev/null)
            # The active scheduler is bracketed (for example [mq-deadline]).
            # Do not rewrite it every cycle: changing an elevator can drain queues.
            case "$available" in
                *"[mq-deadline]"*) : ;;
                *"mq-deadline"*) write_node "$scheduler" mq-deadline ;;
            esac
        fi
    done
}

apply_cpuset() {
    top_app=/dev/cpuset/top-app
    top_tasks="$top_app/tasks"

    write_node "$top_app/cpus" 4-7
    write_node /dev/cpuset/background/cpus 0-3
    write_node /dev/cpuset/system-background/cpus 0-3

    # Do not pin every system_server thread. Keep android.bg and worker
    # threads in their framework-selected groups; promote only latency-critical
    # UI/input/display threads out of foreground's restricted CPU mask.
    [ -w "$top_tasks" ] || return

    for pid in $(pidof system_server 2>/dev/null); do
        for task in /proc/"$pid"/task/*; do
            [ -d "$task" ] || continue
            tid=${task##*/}
            thread_name=$(cat "$task/comm" 2>/dev/null)
            case "$thread_name" in
                android.ui|InputDispatcher|InputReader|android.display|android.anim)
                    # Avoid re-enrolling the same thread and resetting its
                    # affinity on every watchdog pass.
                    if grep -q ':cpuset:/top-app
                    ;;
            esac
        done
    done
}

LAST_SCREEN_STATE=""
log "starting Beryllium STRESS runtime profile (no forced CPU floor; dynamic GPU active range)"
# I/O elevator selection and system_server thread placement are boot-time
# operations. Run them once instead of rescanning/re-enrolling threads forever.
apply_io
apply_cpuset

# Keep lightweight CPU/GPU policy enforcement because vendor power services
# may rewrite tunables. write_node is idempotent, so unchanged values are not
# written back to sysfs.
while true; do
    apply_cpu_governor
    apply_gpu
    apply_memory
    sleep 5
done
 "$task/cgroup" 2>/dev/null; then
                        continue
                    fi
                    # Move the individual TID first: taskset alone cannot
                    # escape the CPU mask imposed by the foreground cpuset.
                    if echo "$tid" > "$top_tasks" 2>/dev/null; then
                        if command -v taskset >/dev/null 2>&1; then
                            taskset -p 0xf0 "$tid" >/dev/null 2>&1
                        fi
                    fi
                    ;;
            esac
        done
    done
}

LAST_SCREEN_STATE=""
log "starting Beryllium STRESS runtime profile (no forced CPU floor; dynamic GPU active range)"
while true; do
    apply_cpu_governor
    apply_gpu
    apply_memory
    apply_io
    apply_cpuset
    sleep 5
done
