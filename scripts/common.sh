#!/usr/bin/env bash
set -euo pipefail

BUILDER_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GKI_ROOT="${GKI_ROOT:-$BUILDER_ROOT/gki-kernel}"
KERNEL_SOURCE="${KERNEL_SOURCE:-$GKI_ROOT/common}"
KERNEL_OUTPUT="${KERNEL_OUTPUT:-$GKI_ROOT/out-x6870}"
RUNNER_TEMP="${RUNNER_TEMP:-${TMPDIR:-/tmp}}"
ROOT_CONFIG="${ROOT_CONFIG:-$RUNNER_TEMP/sukuna-root.config}"
PATCH_STATE="${PATCH_STATE:-$RUNNER_TEMP/sukuna-patch-state}"
