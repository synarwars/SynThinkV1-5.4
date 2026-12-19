# BakaSU CI trigger: keep build workflow synchronized with kernel root integration.
#!/usr/bin/env bash
# ============================================================================
#  SynThinkV1 Kernel Build Script for Xiaomi Poco F1 (beryllium)
#  Kernel: Linux 5.4.302 (arm64 / SDM845)
#  Toolchain: ZyC Clang 15.0.7
#  Author: @synarwars
# ============================================================================

set -euo pipefail

KERNEL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SELF="${SYNTHINK_SELF:-$KERNEL_DIR/compile.sh}"

# ---------------------------------------------------------------------------
#  Configuration
# ---------------------------------------------------------------------------
ARCH="${ARCH:-arm64}"
SUBARCH="${SUBARCH:-arm64}"
DEFCONFIG="${SYNTHINK_DEFCONFIG:-vendor/synthink_defconfig}"
KERNEL_IMAGE="Image.gz-dtb"
OUT_DIR="${SYNTHINK_OUT_DIR:-$KERNEL_DIR/out}"
ZIP_DIR="$OUT_DIR/zip"
ANYKERNEL_DIR="$KERNEL_DIR/tools/AnyKernel3"

TOOLCHAIN="${SYNTHINK_TOOLCHAIN:-clang}"
TOUCH_VARIANT="${SYNTHINK_TOUCH_VARIANT:-nvt}" # nvt | fts
TOOLCHAINS_DIR="${TOOLCHAINS_DIR:-$HOME/toolchains}"
CLANG_DIR="${CLANG_DIR:-$TOOLCHAINS_DIR/zyc-clang-15.0.7}"
TC_DIR="${TC_DIR:-$TOOLCHAINS_DIR/arm-gnu-toolchain-14.2.rel1-x86_64-aarch64-none-linux-gnu}"
TC32_DIR="${TC32_DIR:-$TOOLCHAINS_DIR/arm-gnu-toolchain-14.2.rel1-x86_64-arm-none-linux-gnueabihf}"

JOBS="${JOBS:-$(nproc --all)}"

# Kernel name (edit to bump the version; localversion uses this name only)
KERNEL_NAME="SynThinkV1"
NAME_SUFFIX="${SYNTHINK_NAME_SUFFIX:-}"

# Variant state.
OC_VAL="${SYNTHINK_OC_VAL:-805}"
VARIANT="${SYNTHINK_VARIANT:-se}"   # se | nse | dynamic
DISABLE_AUDIO="${SYNTHINK_DISABLE_AUDIO:-false}"
SKIP_CLEAN=false
RUN_RELEASE=false

# Build-time source paths (patch-and-restore).
GPU_DTS="arch/arm64/boot/dts/qcom/sdm845-v2.dtsi"
GPU_CLK="drivers/clk/qcom/gpucc-sdm845.c"
FSTAB_DTS="arch/arm64/boot/dts/xiaomi/common/xiaomi_common.dtsi"
TOUCH_DTS="arch/arm64/boot/dts/xiaomi/beryllium/beryllium-p0.dtsi"
AUDIO_CONF="techpack/audio/config/sdm845auto.conf"
AUDIO_AUTOCONF="techpack/audio/config/sdm845autoconf.h"

PATCHED_GPU=false
PATCHED_FSTAB=false
PATCHED_TOUCH=false
PATCHED_AUDIO=false

# ---------------------------------------------------------------------------
#  Logging
# ---------------------------------------------------------------------------
log_info()    { printf '\033[1;34m[*]\033[0m %s\n' "$*"; }
log_step()    { printf '\n\033[1;36m==>\033[0m \033[1m%s\033[0m\n' "$*"; }
log_success() { printf '\033[1;32m[+]\033[0m %s\n' "$*"; }
log_warn()    { printf '\033[1;33m[!]\033[0m %s\n' "$*"; }
log_error()   { printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2; }

# ---------------------------------------------------------------------------
#  Toolchain
# ---------------------------------------------------------------------------
setup_toolchain() {
    log_step "Toolchain: ${TOOLCHAIN}"

    if [[ "$TOOLCHAIN" == "gcc" ]]; then
        if [[ ! -x "${TC_DIR}/bin/aarch64-none-linux-gnu-gcc" ]]; then
            log_error "GCC toolchain not found: ${TC_DIR}"
            exit 1
        fi
        if [[ ! -x "${TC32_DIR}/bin/arm-none-linux-gnueabihf-gcc" ]]; then
            log_error "GCC arm32 toolchain not found: ${TC32_DIR}"
            exit 1
        fi
        export PATH="${TC_DIR}/bin:${TC32_DIR}/bin:${PATH}"
        log_info "GCC64: ${TC_DIR}"
        log_info "GCC32: ${TC32_DIR}"
    else
        if [[ ! -x "${CLANG_DIR}/bin/clang" ]]; then
            log_error "Required ZyC Clang 15.0.7 not found: ${CLANG_DIR}"
            log_error "Set CLANG_DIR to the ZyC Clang 15.0.7 toolchain root."
            exit 1
        fi
        export PATH="${CLANG_DIR}/bin:${PATH}"
        local clang_version
        clang_version="$("${CLANG_DIR}/bin/clang" --version | head -n 1)"
        if [[ "$clang_version" != *"15.0.7"* ]]; then
            log_error "Wrong Clang version; expected ZyC Clang 15.0.7, got: $clang_version"
            exit 1
        fi
        log_info "Required ZyC Clang: ${CLANG_DIR}"
        log_info "$clang_version"
    fi

    export ARCH SUBARCH
    export KBUILD_BUILD_USER="${KBUILD_BUILD_USER:-synarwars}"
    export KBUILD_BUILD_HOST="${KBUILD_BUILD_HOST:-SynThinkV1}"
}

# ---------------------------------------------------------------------------
#  Kernel name / make arguments
# ---------------------------------------------------------------------------
compute_kernel_name() {
    # KERNEL_NAME keeps the base name for LOCALVERSION; the variant tag is
    # appended only for the zip name.
    BASE_KERNEL_NAME="${KERNEL_NAME}"
    case "$TOUCH_VARIANT" in
        nvt) KERNEL_NAME="${KERNEL_NAME}-NVT" ;;
        fts) KERNEL_NAME="${KERNEL_NAME}-FTS" ;;
        *) log_error "Unknown touchscreen variant: $TOUCH_VARIANT"; exit 1 ;;
    esac

    if [[ "$VARIANT" == "nse" && "$DISABLE_AUDIO" == "true" ]]; then
        KERNEL_NAME="${KERNEL_NAME}-NSE-Disable-Audio-OC${OC_VAL}"
    elif [[ "$VARIANT" == "nse" ]]; then
        KERNEL_NAME="${KERNEL_NAME}-NSE-OC${OC_VAL}"
    elif [[ "$VARIANT" == "dynamic" && "$DISABLE_AUDIO" == "true" ]]; then
        KERNEL_NAME="${KERNEL_NAME}-Dynamic-Disable-Audio-OC${OC_VAL}"
    elif [[ "$VARIANT" == "dynamic" ]]; then
        KERNEL_NAME="${KERNEL_NAME}-Dynamic-OC${OC_VAL}"
    elif [[ "$DISABLE_AUDIO" == "true" ]]; then
        KERNEL_NAME="${KERNEL_NAME}-Disable-Audio-OC${OC_VAL}"
    else
        KERNEL_NAME="${KERNEL_NAME}${NAME_SUFFIX}-OC${OC_VAL}"
    fi
}

setup_make_args() {
    MAKE_ARGS=(
        "O=${OUT_DIR}"
        "ARCH=${ARCH}"
        "SUBARCH=${SUBARCH}"
    )

    if [[ "$TOOLCHAIN" == "gcc" ]]; then
        MAKE_ARGS+=(
            "CC=${TC_DIR}/bin/aarch64-none-linux-gnu-gcc"
            "LD=${TC_DIR}/bin/aarch64-none-linux-gnu-ld"
            "AR=${TC_DIR}/bin/aarch64-none-linux-gnu-ar"
            "NM=${TC_DIR}/bin/aarch64-none-linux-gnu-nm"
            "OBJCOPY=${TC_DIR}/bin/aarch64-none-linux-gnu-objcopy"
            "OBJDUMP=${TC_DIR}/bin/aarch64-none-linux-gnu-objdump"
            "STRIP=${TC_DIR}/bin/aarch64-none-linux-gnu-strip"
            "CROSS_COMPILE=aarch64-none-linux-gnu-"
            "CROSS_COMPILE_ARM32=arm-none-linux-gnueabihf-"
            "LOCALVERSION=-${BASE_KERNEL_NAME}"
        )
    else
        MAKE_ARGS+=(
            "LLVM=1"
            "LLVM_IAS=1"
            "CC=clang"
            "LD=ld.lld"
            "AR=llvm-ar"
            "NM=llvm-nm"
            "OBJCOPY=llvm-objcopy"
            "OBJDUMP=llvm-objdump"
            "STRIP=llvm-strip"
            "OBJSIZE=llvm-size"
            "READELF=llvm-readelf"
            "CROSS_COMPILE=aarch64-linux-gnu-"
            "CROSS_COMPILE_ARM32=arm-linux-gnueabi-"
            "CLANG_TRIPLE=aarch64-linux-gnu-"
            "LOCALVERSION=-${BASE_KERNEL_NAME}"
        )
    fi
}

# ---------------------------------------------------------------------------
#  Safety: build-time source paths
# ---------------------------------------------------------------------------
target_paths() {
    printf '%s\n' "$GPU_DTS" "$GPU_CLK" "$FSTAB_DTS" "$TOUCH_DTS"
    if [[ "$DISABLE_AUDIO" == "true" ]]; then
        printf '%s\n' "$AUDIO_CONF" "$AUDIO_AUTOCONF"
    fi
}

ensure_targets_clean() {
    local -a paths
    mapfile -t paths < <(target_paths)

    local dirty
    dirty="$(git -C "$KERNEL_DIR" status --porcelain -- "${paths[@]}")"
    if [[ -n "$dirty" ]]; then
        log_error "Refusing to patch: build-time source paths are dirty:"
        printf '%s\n' "$dirty" >&2
        log_error "Run './compile.sh --restore' to restore tracked build-time files,"
        log_error "or commit/stash the changes explicitly before building."
        exit 1
    fi
}

apply_gpu_oc() {
    local patch="patches/gpu-oc/oc-${OC_VAL}.patch"
    [[ -f "$patch" ]] || { log_error "Missing GPU OC patch: ${patch}"; exit 1; }

    log_step "Applying GPU OC: OC${OC_VAL}"
    git -C "$KERNEL_DIR" apply --check "$patch"
    git -C "$KERNEL_DIR" apply "$patch"
    PATCHED_GPU=true
}

apply_fstab_variant() {
    [[ "$VARIANT" == "dynamic" ]] && { log_info "Dynamic variant: skipping fstab injection"; return 0; }

    local patch="patches/fstab/fstab-default.patch"
    if [[ "$VARIANT" == "nse" ]]; then
        patch="patches/fstab/fstab-nse.patch"
    elif [[ "$VARIANT" != "se" ]]; then
        log_error "Unknown fstab variant: ${VARIANT}"
        exit 1
    fi

    [[ -f "$patch" ]] || { log_error "Missing fstab patch: ${patch}"; exit 1; }

    log_step "Applying fstab variant: ${VARIANT}"
    git -C "$KERNEL_DIR" apply --check "$patch"
    git -C "$KERNEL_DIR" apply "$patch"
    PATCHED_FSTAB=true
}

apply_touch_variant() {
    local file="$KERNEL_DIR/$TOUCH_DTS"
    log_step "Selecting touchscreen profile: $TOUCH_VARIANT"

    python3 - "$file" "$TOUCH_VARIANT" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
variant = sys.argv[2]
text = path.read_text()

def set_node_status(source, node, status):
    marker = "\t" + node + " {"
    start = source.find(marker)
    if start < 0:
        raise SystemExit("missing touchscreen node: " + node)
    brace = source.find("{", start)
    depth = 0
    end = -1
    for pos in range(brace, len(source)):
        if source[pos] == "{":
            depth += 1
        elif source[pos] == "}":
            depth -= 1
            if depth == 0:
                end = pos + 1
                break
    if end < 0:
        raise SystemExit("unclosed touchscreen node: " + node)
    block = source[start:end]
    # Vendor DTS variants may omit status entirely. Normalize active status
    # assignments, or insert one when absent, without requiring an exact count.
    import re
    status_re = re.compile(r'(?m)^([ \t]*)status\s*=\s*"[^"]*"\s*;[ \t]*$')
    matches = list(status_re.finditer(block))
    if matches:
        indent = matches[0].group(1)
        block = status_re.sub("", block)
        brace = block.find("{")
        block = block[:brace + 1] + "\n" + indent + 'status = "' + status + '";' + block[brace + 1:]
    else:
        node_line = source.rfind("\n", 0, start) + 1
        node_indent = source[node_line:start]
        property_indent = node_indent + "\t\t"
        brace = block.find("{")
        block = block[:brace + 1] + "\n" + property_indent + 'status = "' + status + '";' + block[brace + 1:]
    return source[:start] + block + source[end:]

if variant == "nvt":
    text = set_node_status(text, "focaltech@38", "disabled")
    text = set_node_status(text, "novatek@62", "ok")
elif variant == "fts":
    text = set_node_status(text, "novatek@62", "disabled")
    text = set_node_status(text, "focaltech@38", "ok")
else:
    raise SystemExit("unsupported touchscreen variant: " + variant)

path.write_text(text)
PY
    PATCHED_TOUCH=true

    if [[ "$TOUCH_VARIANT" == "nvt" ]]; then
        grep -A3 'novatek@62 {' "$file" | grep -q 'status = "ok";'
        grep -A3 'focaltech@38 {' "$file" | grep -q 'status = "disabled";'
    else
        grep -A3 'novatek@62 {' "$file" | grep -q 'status = "disabled";'
        grep -A3 'focaltech@38 {' "$file" | grep -q 'status = "ok";'
    fi
    log_success "Only $TOUCH_VARIANT touchscreen node is enabled"
}

disable_audio_configs() {
    [[ "$DISABLE_AUDIO" == "true" ]] || return 0

    log_step "Disabling Audio Configurations"
    [[ -f "$AUDIO_CONF" ]]     || { log_error "Missing ${AUDIO_CONF}"; exit 1; }
    [[ -f "$AUDIO_AUTOCONF" ]] || { log_error "Missing ${AUDIO_AUTOCONF}"; exit 1; }

    local AUDIO_CONFIGS=(
        "CONFIG_SND_SOC_SDM845"
        "CONFIG_SND_SOC_MACHINE_SDM845"
        "CONFIG_SND_SOC_WCD934X"
        "CONFIG_SND_SOC_WCD934X_DSD"
        "CONFIG_SND_SOC_WCD934X_MBHC"
        "CONFIG_SND_SOC_WCD9XXX_V2"
        "CONFIG_SND_SOC_WCD_MBHC"
        "CONFIG_SND_SOC_WCD_MBHC_ADC"
        "CONFIG_SND_SOC_WCD_SPI"
        "CONFIG_SND_SOC_WSA881X"
        "CONFIG_SOUNDWIRE_WCD_CTRL"
        "CONFIG_WCD9XXX_CODEC_CORE"
        "CONFIG_WCD_DSP_GLINK"
        "CONFIG_WCD_SPI_AC"
    )

    local cfg changes=0
    for cfg in "${AUDIO_CONFIGS[@]}"; do
        # techpack/audio/config/sdm845auto.conf uses "export CONFIG_X=y".
        if grep -q "^export ${cfg}=y" "$AUDIO_CONF"; then
            sed -i "s/^export ${cfg}=y/# ${cfg} is not set/" "$AUDIO_CONF"
            changes=$((changes + 1))
        fi
        # sdm845autoconf.h uses "#define CONFIG_X 1".
        if grep -q "^#define ${cfg} 1" "$AUDIO_AUTOCONF"; then
            sed -i "s/^#define ${cfg} 1/#undef ${cfg}/" "$AUDIO_AUTOCONF"
            changes=$((changes + 1))
        fi
    done

    if (( changes == 0 )); then
        log_warn "No known audio config matched in the techpack config files"
    else
        log_success "Disabled ${changes} audio config entr(y|ies)"
    fi
    PATCHED_AUDIO=true
}

restore_source() {
    local -a paths=()
    $PATCHED_GPU   && paths+=("$GPU_DTS" "$GPU_CLK")
    $PATCHED_FSTAB && paths+=("$FSTAB_DTS")
    $PATCHED_TOUCH && paths+=("$TOUCH_DTS")
    $PATCHED_AUDIO && paths+=("$AUDIO_CONF" "$AUDIO_AUTOCONF")

    if (( ${#paths[@]} )); then
        git -C "$KERNEL_DIR" checkout -- "${paths[@]}"
        log_info "Restored build-time source files: ${paths[*]}"
    fi

    PATCHED_GPU=false
    PATCHED_FSTAB=false
    PATCHED_TOUCH=false
    PATCHED_AUDIO=false
}

restore_all() {
    log_step "Restoring known build-time source files"
    git -C "$KERNEL_DIR" checkout -- \
        "$GPU_DTS" "$GPU_CLK" "$FSTAB_DTS" "$TOUCH_DTS" "$AUDIO_CONF" "$AUDIO_AUTOCONF" 2>/dev/null || true
    rm -f "${AUDIO_CONF}.bak" "${AUDIO_AUTOCONF}.bak"
    log_success "Build-time source files restored"
}

# ---------------------------------------------------------------------------
#  Build steps
# ---------------------------------------------------------------------------
clean_build() {
    log_step "Cleaning Build Directory"
    rm -rf "$OUT_DIR"
    mkdir -p "$OUT_DIR"
    log_success "Clean build directory created: ${OUT_DIR}"
}

generate_defconfig() {
    log_step "Generating Defconfig: ${DEFCONFIG}"

    make -C "$KERNEL_DIR" "${MAKE_ARGS[@]}" -j"${JOBS}" "${DEFCONFIG}"

    if [[ ! -f "${OUT_DIR}/.config" ]]; then
        log_error "Failed to generate .config from ${DEFCONFIG}"
        exit 1
    fi

    if [[ -n "${SYNTHINK_CONFIG_FRAGMENT:-}" ]]; then
        local fragment="${SYNTHINK_CONFIG_FRAGMENT}"
        [[ "$fragment" = /* ]] || fragment="$KERNEL_DIR/$fragment"
        if [[ ! -f "$fragment" ]]; then
            log_error "Missing requested config fragment: $fragment"
            exit 1
        fi
        log_step "Merging isolated config fragment: $fragment"
        "$KERNEL_DIR/scripts/kconfig/merge_config.sh" -m -O "$OUT_DIR" "$OUT_DIR/.config" "$fragment"
        make -C "$KERNEL_DIR" "${MAKE_ARGS[@]}" -j"${JOBS}" olddefconfig
        if grep -q "^CONFIG_ZRAM_WRITEBACK=y$" "$fragment"; then
            grep -qx "CONFIG_ZRAM_WRITEBACK=y" "$OUT_DIR/.config" || {
                log_error "ZRAM writeback was requested but is unavailable in the resolved config"
                exit 1
            }
        fi
    fi
    log_success "Defconfig generated"
build_kernel() {
    log_step "Building Kernel (${KERNEL_NAME})"
    mkdir -p "$OUT_DIR"
    rm -f "$OUT_DIR/.version"

    set +e
    make -C "$KERNEL_DIR" "${MAKE_ARGS[@]}" -j"${JOBS}" "${KERNEL_IMAGE}" 2>&1 | tee "$OUT_DIR/build.log"
    local rc=${PIPESTATUS[0]}
    set -e

    if (( rc != 0 )); then
        log_error "Kernel build failed (exit ${rc}); see ${OUT_DIR}/build.log"
        exit "$rc"
    fi

    local image="${OUT_DIR}/arch/arm64/boot/${KERNEL_IMAGE}"
    if [[ ! -f "$image" ]]; then
        log_error "Build finished but ${image} is missing"
        exit 1
    fi

    grep -iE 'warning:|error:' "$OUT_DIR/build.log" > "$OUT_DIR/warning.log" 2>/dev/null || true
    log_success "Kernel image: ${image}"
}

package_zip() {
    local image="${OUT_DIR}/arch/arm64/boot/${KERNEL_IMAGE}"
    [[ -f "$image" ]] || { log_error "Missing kernel image: ${image}"; exit 1; }
    [[ -f "${ANYKERNEL_DIR}/anykernel.sh" ]] || { log_error "AnyKernel3 not found at ${ANYKERNEL_DIR}"; exit 1; }
    [[ -f "$KERNEL_DIR/packaging/beryllium-anykernel.sh" ]] || { log_error "Missing beryllium installer configuration"; exit 1; }

    log_step "Packaging AnyKernel3: ${KERNEL_NAME}.zip"

    local stage="${OUT_DIR}/anykernel_staging"
    rm -rf "$stage"
    mkdir -p "$stage"
    cp -a "${ANYKERNEL_DIR}/." "$stage/"
    rm -rf "$stage/.git" "$stage/.idea" "$stage/.github"
    # Never ship AnyKernel3 upstream placeholder targets (e.g. maguro).
    cp "$KERNEL_DIR/packaging/beryllium-anykernel.sh" "$stage/anykernel.sh"
    sed -i "s/^kernel.string=.*/kernel.string=SynThinkV1-${TOUCH_VARIANT^^} by @synarwars/" "$stage/anykernel.sh"
    sed -i "s/Installing SynThinkV1 for POCO F1/Installing SynThinkV1-${TOUCH_VARIANT^^} for POCO F1/" "$stage/anykernel.sh"

    cp "$image" "$stage/${KERNEL_IMAGE}"
    printf '%s\n' "$KERNEL_NAME" > "$stage/kernel_name"

    mkdir -p "$ZIP_DIR"
    rm -f "${ZIP_DIR}/${KERNEL_NAME}.zip"
    (
        cd "$stage"
        zip -r9 "${ZIP_DIR}/${KERNEL_NAME}.zip" . \
            -x '*.git*' '*README*' '*LICENSE*' '*.md' >/dev/null
    )

    log_success "Zip: ${ZIP_DIR}/${KERNEL_NAME}.zip"
}

regen_defconfig() {
    log_step "Regenerating ${DEFCONFIG} from out/.config"
    mkdir -p "$OUT_DIR"
    make -C "$KERNEL_DIR" "${MAKE_ARGS[@]}" -j"${JOBS}" savedefconfig

    if [[ ! -f "${OUT_DIR}/defconfig" ]]; then
        log_error "savedefconfig did not produce ${OUT_DIR}/defconfig"
        exit 1
    fi

    cp "${OUT_DIR}/defconfig" "$KERNEL_DIR/arch/arm64/configs/${DEFCONFIG}"
    log_success "Updated arch/arm64/configs/${DEFCONFIG}"
}

preflight_check() {
    log_step "Pre-flight Checks"

    if [[ ! -f "$KERNEL_DIR/arch/arm64/configs/${DEFCONFIG}" ]]; then
        log_error "Defconfig not found: arch/arm64/configs/${DEFCONFIG}"
        exit 1
    fi
    if [[ ! -f "${ANYKERNEL_DIR}/anykernel.sh" ]]; then
        log_error "AnyKernel3 not found: ${ANYKERNEL_DIR}"
        exit 1
    fi

    log_info "Kernel:    ${KERNEL_NAME}"
    log_info "Defconfig: ${DEFCONFIG}"
    log_info "Image:     ${KERNEL_IMAGE}"
    log_info "Jobs:      ${JOBS}"
    log_success "Pre-flight checks passed"
}

# ---------------------------------------------------------------------------
#  Release matrix
# ---------------------------------------------------------------------------
run_release_builds() {
    log_step "Release: 12 builds (SE/NSE/Dynamic x OC805/820/835/844, no no-audio)"
    "$SELF" --dirty
    "$SELF" --820 --dirty
    "$SELF" --835 --dirty
    "$SELF" --844 --dirty
    "$SELF" --nse --dirty
    "$SELF" --nse --820 --dirty
    "$SELF" --nse --835 --dirty
    "$SELF" --nse --844 --dirty
    "$SELF" --dynamic --dirty
    "$SELF" --dynamic --820 --dirty
    "$SELF" --dynamic --835 --dirty
    "$SELF" --dynamic --844 --dirty
    log_success "Release matrix complete"
}

# ---------------------------------------------------------------------------
#  Help
# ---------------------------------------------------------------------------
show_help() {
    cat <<EOF
SynThinkV1 Linux 5.4 build script

Usage: ./compile.sh [options]

Actions:
  (no action)   Clean (unless --dirty), defconfig, build, and zip one variant
  --dirty       Skip the automatic clean for a default build
  --touch-nvt   Build the NVT-only touchscreen package
  --touch-fts   Build the FTS-only touchscreen package
  --clean       Remove out/ and exit
  --defconfig   Generate vendor/synthink_defconfig only
  --build       Build Image.gz-dtb only
  --zip         Package the built Image.gz-dtb into AnyKernel3 zip only
  --regen       Write out/.config back to arch/arm64/configs/vendor/synthink_defconfig
  --restore     Restore the tracked build-time source files
  --release     Run the 12-build release matrix (SE/NSE/Dynamic x 805/820/835/844)
  --help        Show this help

Kernel naming (edit KERNEL_NAME in this script to bump the version):
  default       SynThinkV1-NVT-OC805 (use --touch-fts for FTS)
  --nse         SynThinkV1-NSE-OC805
  --dynamic     SynThinkV1-Dynamic-OC805
  --no-audio    SynThinkV1-Disable-Audio-OC805 (manual only, not in --release)
  localversion  uses the base name only, e.g. 5.4.302-SynThinkV1

Variants:
  --805 | --820 | --835 | --844   GPU OC target (default 805)
  --nse                            fstab without system_ext
  --dynamic                        skip fstab injection
  --no-audio                       disable techpack audio configs

Toolchain overrides:
  SYNTHINK_TOOLCHAIN=gcc       use the ARM GNU GCC toolchain (or use ./gcompile.sh)
  --clang-dir=PATH          clang toolchain root (expects PATH/bin/clang)
  --tc-dir=PATH             GCC aarch64 root
  --tc32-dir=PATH           GCC arm32 root
  SYNTHINK_NAME_SUFFIX=...     extra suffix appended to the zip name only
EOF
}

# ---------------------------------------------------------------------------
#  Argument parsing
# ---------------------------------------------------------------------------
ACTION_LIST=()
declare -a EXPLICIT_ACTIONS=()

while (( $# )); do
    case "$1" in
        --805|--820|--835|--844) OC_VAL="${1#--}" ;;
        --nse)      VARIANT="nse" ;;
        --dynamic)  VARIANT="dynamic" ;;
        --no-audio) DISABLE_AUDIO="true" ;;
        --touch-nvt) TOUCH_VARIANT="nvt" ;;
        --touch-fts) TOUCH_VARIANT="fts" ;;
        --dirty)    SKIP_CLEAN=true ;;
        --clean)    ACTION_LIST+=(clean); EXPLICIT_ACTIONS+=(clean) ;;
        --defconfig) ACTION_LIST+=(defconfig); EXPLICIT_ACTIONS+=(defconfig) ;;
        --build)    ACTION_LIST+=(build); EXPLICIT_ACTIONS+=(build) ;;
        --zip)      ACTION_LIST+=(zip); EXPLICIT_ACTIONS+=(zip) ;;
        --regen)    ACTION_LIST+=(regen); EXPLICIT_ACTIONS+=(regen) ;;
        --restore)  ACTION_LIST+=(restore); EXPLICIT_ACTIONS+=(restore) ;;
        --release)  RUN_RELEASE=true ;;
        --clang-dir=*) CLANG_DIR="${1#*=}" ;;
        --tc-dir=*)    TC_DIR="${1#*=}" ;;
        --tc32-dir=*)  TC32_DIR="${1#*=}" ;;
        -h|--help)  show_help; exit 0 ;;
        *)
            log_error "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
    shift
done

# ---------------------------------------------------------------------------
#  Main
# ---------------------------------------------------------------------------

print_banner() {
    printf '\n\033[1;36m'
    # Single SynThink wordmark; lamp is positioned as the i-dot accent.
    printf '     💡\n'
    printf '  SynThink\n'
    printf '\033[0m\033[1;37m by @synarwars\033[0m\n\n'
}
print_banner
if $RUN_RELEASE; then
    run_release_builds
    exit 0
fi

compute_kernel_name
setup_toolchain
setup_make_args

if (( ${#ACTION_LIST[@]} == 0 )); then
    ACTION_LIST=(defconfig build zip)
    if ! $SKIP_CLEAN; then
        ACTION_LIST=(clean "${ACTION_LIST[@]}")
    fi
fi

# Patches are only needed for defconfig/build/regen. Packaging alone is not
# a reason to touch tracked sources.
NEED_PATCH=false
for action in "${ACTION_LIST[@]}"; do
    case "$action" in
        defconfig|build|regen) NEED_PATCH=true ;;
    esac
done

if $NEED_PATCH; then
    preflight_check
    ensure_targets_clean
    trap 'restore_source' EXIT
    apply_gpu_oc
    apply_fstab_variant
    apply_touch_variant
    disable_audio_configs
fi

for action in "${ACTION_LIST[@]}"; do
    case "$action" in
        clean)     clean_build ;;
        defconfig) generate_defconfig ;;
        build)     build_kernel ;;
        zip)       package_zip ;;
        regen)     regen_defconfig ;;
        restore)   restore_all ;;
        *)         log_error "Unknown action: ${action}"; exit 1 ;;
    esac
done
 "$fragment"; then
            grep -qx 'CONFIG_ZRAM_WRITEBACK=y' "$OUT_DIR/.config" || {
                log_error "ZRAM writeback was requested but is unavailable in the resolved config"
                exit 1
            }
        fi
    fi
    log_success "Defconfig generated"
}

build_kernel() {
    log_step "Building Kernel (${KERNEL_NAME})"
    mkdir -p "$OUT_DIR"
    rm -f "$OUT_DIR/.version"

    set +e
    make -C "$KERNEL_DIR" "${MAKE_ARGS[@]}" -j"${JOBS}" "${KERNEL_IMAGE}" 2>&1 | tee "$OUT_DIR/build.log"
    local rc=${PIPESTATUS[0]}
    set -e

    if (( rc != 0 )); then
        log_error "Kernel build failed (exit ${rc}); see ${OUT_DIR}/build.log"
        exit "$rc"
    fi

    local image="${OUT_DIR}/arch/arm64/boot/${KERNEL_IMAGE}"
    if [[ ! -f "$image" ]]; then
        log_error "Build finished but ${image} is missing"
        exit 1
    fi

    grep -iE 'warning:|error:' "$OUT_DIR/build.log" > "$OUT_DIR/warning.log" 2>/dev/null || true
    log_success "Kernel image: ${image}"
}

package_zip() {
    local image="${OUT_DIR}/arch/arm64/boot/${KERNEL_IMAGE}"
    [[ -f "$image" ]] || { log_error "Missing kernel image: ${image}"; exit 1; }
    [[ -f "${ANYKERNEL_DIR}/anykernel.sh" ]] || { log_error "AnyKernel3 not found at ${ANYKERNEL_DIR}"; exit 1; }
    [[ -f "$KERNEL_DIR/packaging/beryllium-anykernel.sh" ]] || { log_error "Missing beryllium installer configuration"; exit 1; }

    log_step "Packaging AnyKernel3: ${KERNEL_NAME}.zip"

    local stage="${OUT_DIR}/anykernel_staging"
    rm -rf "$stage"
    mkdir -p "$stage"
    cp -a "${ANYKERNEL_DIR}/." "$stage/"
    rm -rf "$stage/.git" "$stage/.idea" "$stage/.github"
    # Never ship AnyKernel3 upstream placeholder targets (e.g. maguro).
    cp "$KERNEL_DIR/packaging/beryllium-anykernel.sh" "$stage/anykernel.sh"
    sed -i "s/^kernel.string=.*/kernel.string=SynThinkV1-${TOUCH_VARIANT^^} by @synarwars/" "$stage/anykernel.sh"
    sed -i "s/Installing SynThinkV1 for POCO F1/Installing SynThinkV1-${TOUCH_VARIANT^^} for POCO F1/" "$stage/anykernel.sh"

    cp "$image" "$stage/${KERNEL_IMAGE}"
    printf '%s\n' "$KERNEL_NAME" > "$stage/kernel_name"

    mkdir -p "$ZIP_DIR"
    rm -f "${ZIP_DIR}/${KERNEL_NAME}.zip"
    (
        cd "$stage"
        zip -r9 "${ZIP_DIR}/${KERNEL_NAME}.zip" . \
            -x '*.git*' '*README*' '*LICENSE*' '*.md' >/dev/null
    )

    log_success "Zip: ${ZIP_DIR}/${KERNEL_NAME}.zip"
}

regen_defconfig() {
    log_step "Regenerating ${DEFCONFIG} from out/.config"
    mkdir -p "$OUT_DIR"
    make -C "$KERNEL_DIR" "${MAKE_ARGS[@]}" -j"${JOBS}" savedefconfig

    if [[ ! -f "${OUT_DIR}/defconfig" ]]; then
        log_error "savedefconfig did not produce ${OUT_DIR}/defconfig"
        exit 1
    fi

    cp "${OUT_DIR}/defconfig" "$KERNEL_DIR/arch/arm64/configs/${DEFCONFIG}"
    log_success "Updated arch/arm64/configs/${DEFCONFIG}"
}

preflight_check() {
    log_step "Pre-flight Checks"

    if [[ ! -f "$KERNEL_DIR/arch/arm64/configs/${DEFCONFIG}" ]]; then
        log_error "Defconfig not found: arch/arm64/configs/${DEFCONFIG}"
        exit 1
    fi
    if [[ ! -f "${ANYKERNEL_DIR}/anykernel.sh" ]]; then
        log_error "AnyKernel3 not found: ${ANYKERNEL_DIR}"
        exit 1
    fi

    log_info "Kernel:    ${KERNEL_NAME}"
    log_info "Defconfig: ${DEFCONFIG}"
    log_info "Image:     ${KERNEL_IMAGE}"
    log_info "Jobs:      ${JOBS}"
    log_success "Pre-flight checks passed"
}

# ---------------------------------------------------------------------------
#  Release matrix
# ---------------------------------------------------------------------------
run_release_builds() {
    log_step "Release: 12 builds (SE/NSE/Dynamic x OC805/820/835/844, no no-audio)"
    "$SELF" --dirty
    "$SELF" --820 --dirty
    "$SELF" --835 --dirty
    "$SELF" --844 --dirty
    "$SELF" --nse --dirty
    "$SELF" --nse --820 --dirty
    "$SELF" --nse --835 --dirty
    "$SELF" --nse --844 --dirty
    "$SELF" --dynamic --dirty
    "$SELF" --dynamic --820 --dirty
    "$SELF" --dynamic --835 --dirty
    "$SELF" --dynamic --844 --dirty
    log_success "Release matrix complete"
}

# ---------------------------------------------------------------------------
#  Help
# ---------------------------------------------------------------------------
show_help() {
    cat <<EOF
SynThinkV1 Linux 5.4 build script

Usage: ./compile.sh [options]

Actions:
  (no action)   Clean (unless --dirty), defconfig, build, and zip one variant
  --dirty       Skip the automatic clean for a default build
  --touch-nvt   Build the NVT-only touchscreen package
  --touch-fts   Build the FTS-only touchscreen package
  --clean       Remove out/ and exit
  --defconfig   Generate vendor/synthink_defconfig only
  --build       Build Image.gz-dtb only
  --zip         Package the built Image.gz-dtb into AnyKernel3 zip only
  --regen       Write out/.config back to arch/arm64/configs/vendor/synthink_defconfig
  --restore     Restore the tracked build-time source files
  --release     Run the 12-build release matrix (SE/NSE/Dynamic x 805/820/835/844)
  --help        Show this help

Kernel naming (edit KERNEL_NAME in this script to bump the version):
  default       SynThinkV1-NVT-OC805 (use --touch-fts for FTS)
  --nse         SynThinkV1-NSE-OC805
  --dynamic     SynThinkV1-Dynamic-OC805
  --no-audio    SynThinkV1-Disable-Audio-OC805 (manual only, not in --release)
  localversion  uses the base name only, e.g. 5.4.302-SynThinkV1

Variants:
  --805 | --820 | --835 | --844   GPU OC target (default 805)
  --nse                            fstab without system_ext
  --dynamic                        skip fstab injection
  --no-audio                       disable techpack audio configs

Toolchain overrides:
  SYNTHINK_TOOLCHAIN=gcc       use the ARM GNU GCC toolchain (or use ./gcompile.sh)
  --clang-dir=PATH          clang toolchain root (expects PATH/bin/clang)
  --tc-dir=PATH             GCC aarch64 root
  --tc32-dir=PATH           GCC arm32 root
  SYNTHINK_NAME_SUFFIX=...     extra suffix appended to the zip name only
EOF
}

# ---------------------------------------------------------------------------
#  Argument parsing
# ---------------------------------------------------------------------------
ACTION_LIST=()
declare -a EXPLICIT_ACTIONS=()

while (( $# )); do
    case "$1" in
        --805|--820|--835|--844) OC_VAL="${1#--}" ;;
        --nse)      VARIANT="nse" ;;
        --dynamic)  VARIANT="dynamic" ;;
        --no-audio) DISABLE_AUDIO="true" ;;
        --touch-nvt) TOUCH_VARIANT="nvt" ;;
        --touch-fts) TOUCH_VARIANT="fts" ;;
        --dirty)    SKIP_CLEAN=true ;;
        --clean)    ACTION_LIST+=(clean); EXPLICIT_ACTIONS+=(clean) ;;
        --defconfig) ACTION_LIST+=(defconfig); EXPLICIT_ACTIONS+=(defconfig) ;;
        --build)    ACTION_LIST+=(build); EXPLICIT_ACTIONS+=(build) ;;
        --zip)      ACTION_LIST+=(zip); EXPLICIT_ACTIONS+=(zip) ;;
        --regen)    ACTION_LIST+=(regen); EXPLICIT_ACTIONS+=(regen) ;;
        --restore)  ACTION_LIST+=(restore); EXPLICIT_ACTIONS+=(restore) ;;
        --release)  RUN_RELEASE=true ;;
        --clang-dir=*) CLANG_DIR="${1#*=}" ;;
        --tc-dir=*)    TC_DIR="${1#*=}" ;;
        --tc32-dir=*)  TC32_DIR="${1#*=}" ;;
        -h|--help)  show_help; exit 0 ;;
        *)
            log_error "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
    shift
done

# ---------------------------------------------------------------------------
#  Main
# ---------------------------------------------------------------------------

print_banner() {
    printf '\n\033[1;36m'
    # Single SynThink wordmark; lamp is positioned as the i-dot accent.
    printf '     💡\n'
    printf '  SynThink\n'
    printf '\033[0m\033[1;37m by @synarwars\033[0m\n\n'
}
print_banner
if $RUN_RELEASE; then
    run_release_builds
    exit 0
fi

compute_kernel_name
setup_toolchain
setup_make_args

if (( ${#ACTION_LIST[@]} == 0 )); then
    ACTION_LIST=(defconfig build zip)
    if ! $SKIP_CLEAN; then
        ACTION_LIST=(clean "${ACTION_LIST[@]}")
    fi
fi

# Patches are only needed for defconfig/build/regen. Packaging alone is not
# a reason to touch tracked sources.
NEED_PATCH=false
for action in "${ACTION_LIST[@]}"; do
    case "$action" in
        defconfig|build|regen) NEED_PATCH=true ;;
    esac
done

if $NEED_PATCH; then
    preflight_check
    ensure_targets_clean
    trap 'restore_source' EXIT
    apply_gpu_oc
    apply_fstab_variant
    apply_touch_variant
    disable_audio_configs
fi

for action in "${ACTION_LIST[@]}"; do
    case "$action" in
        clean)     clean_build ;;
        defconfig) generate_defconfig ;;
        build)     build_kernel ;;
        zip)       package_zip ;;
        regen)     regen_defconfig ;;
        restore)   restore_all ;;
        *)         log_error "Unknown action: ${action}"; exit 1 ;;
    esac
done
