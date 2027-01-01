#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../../scripts/common.sh"
enter_kernel_source

setup_script="$RUNNER_TEMP/resukisu-setup.sh"
curl -fsSL https://raw.githubusercontent.com/ReSukiSU/ReSukiSU/main/kernel/setup.sh \
  -o "$setup_script"
bash "$setup_script"
rm -f "$setup_script"
