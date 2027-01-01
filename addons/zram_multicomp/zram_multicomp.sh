#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../../scripts/common.sh"
enter_kernel_source
mkdir -p "$PATCH_STATE"
: > "$PATCH_STATE/zram_multicomp"
