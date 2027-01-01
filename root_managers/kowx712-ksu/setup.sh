#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../../scripts/common.sh"

setup_script="$RUNNER_TEMP/kowx712-ksu-setup.sh"
curl -fsSL https://raw.githubusercontent.com/KOWX712/KernelSU/main/kernel/setup.sh \
  -o "$setup_script"
bash "$setup_script"
rm -f "$setup_script"
