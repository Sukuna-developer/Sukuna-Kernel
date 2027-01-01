#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../../scripts/common.sh"
enter_kernel_source

setup_script="$RUNNER_TEMP/sukisu-ultra-setup.sh"
curl -fsSL https://raw.githubusercontent.com/SukiSU-Nova/SukiSU-Nova/main/kernel/setup.sh \
  -o "$setup_script"
bash "$setup_script"
rm -f "$setup_script"
