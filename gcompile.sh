#!/usr/bin/env bash
# ============================================================================
#  SynThinkV1 Linux 5.4 build - ARM GNU GCC variant
#
#  Thin wrapper around compile.sh. Only selects the GCC toolchain; every other
#  option and build step remains in compile.sh. Extra arguments pass through.
# ============================================================================

set -euo pipefail

KERNEL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

export SYNTHINK_TOOLCHAIN="gcc"
export HYDRA_SELF="${KERNEL_DIR}/gcompile.sh"

exec "${KERNEL_DIR}/compile.sh" "$@"
