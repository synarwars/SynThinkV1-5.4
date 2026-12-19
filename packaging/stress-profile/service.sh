#!/system/bin/sh
MODDIR=${0%/*}
LOG=/data/adb/synthink-stress-profile.log
ORIG="$MODDIR/.original"
mkdir -p "$ORIG"

log() {
    echo "[service] $*" >> "$LOG"
}

write_node() {
    node="$1"
    value="$2"
    [ -w "$node" ] || return 1
    echo "$value" > "$node" 2>/dev/null
}

screen_state() {
    if [ -r /sys/class/graphics/fb0/blank ]; then
        blank=$(cat /sys/class/graphics/fb0/blank 2>/dev/null)
        [ "$blank" = "0" ] && return 0
        return 1
    fi
    if dumpsys power 2>/dev/null | grep -q 'Display Power: state=ON'; then
        return 0
    fi
    if dumpsys display 2>/dev/null | grep -q 'mScreenState=ON'; then
        return 0
    fi
    return 1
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

apply_screen_floor() {
    if screen_state; then
        state=on
    else
        state=off
    fi

    for policy in /sys/devices/system/cpu/cpufreq/policy*; do
        [ -d "$policy" ] || continue
        name=$(basename "$policy")
        min_node="$policy/scaling_min_freq"
        max_node="$policy/scaling_max_freq"
        [ -r "$min_node" ] && [ -r "$max_node" ] || continue
        saved="$ORIG/$name.min"
        if [ ! -f "$saved" ]; then
            cat "$min_node" > "$saved" 2>/dev/null
        fi

        if [ "$state" = "on" ]; then
            max_freq=$(cat "$max_node" 2>/dev/null)
            floor=1209600
            case "$max_freq" in
                ''|*[!0-9]*) continue ;;
            esac
            # A thermal/policy cap below the requested floor wins: do not
            # raise the minimum to the thermally reduced maximum.
            if [ "$max_freq" -lt "$floor" ]; then
                original=$(cat "$saved" 2>/dev/null)
                write_node "$min_node" "$original"
                continue
            fi
            write_node "$min_node" "$floor"
        elif [ -r "$saved" ]; then
            original=$(cat "$saved" 2>/dev/null)
            write_node "$min_node" "$original"
        fi
    done
    [ "$state" = "$LAST_SCREEN_STATE" ] || log "screen=$state CPU floor updated"
    LAST_SCREEN_STATE="$state"
}

apply_gpu() {
    gpu=/sys/class/kgsl/kgsl-3d0
    [ -d "$gpu" ] || return
    # Beryllium 4.9 active range: level 0 is maximum, level 6 is
    # the lowest active level; level 7 is the zero-frequency idle sentinel.
    write_node "$gpu/max_pwrlevel" 0
    write_node "$gpu/min_pwrlevel" 6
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
            case " $available " in
                *" mq-deadline "*) write_node "$scheduler" mq-deadline ;;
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
log "starting Beryllium STRESS runtime profile"
while true; do
    apply_cpu_governor
    apply_screen_floor
    apply_gpu
    apply_memory
    apply_io
    apply_cpuset
    sleep 5
done
