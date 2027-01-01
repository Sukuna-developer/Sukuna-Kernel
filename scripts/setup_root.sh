#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"

ROOT_MANAGER="${ROOT_MANAGER:-finasu}"
mkdir -p "$(dirname "$ROOT_CONFIG")"
enter_kernel_source
manager_dir="$BUILDER_ROOT/root_managers/$ROOT_MANAGER"
manager_config="$manager_dir/$ROOT_MANAGER.config"
if [[ "$ROOT_MANAGER" == "vanilla" ]]; then
  printf 'CONFIG_KSU=n\n' > "$ROOT_CONFIG"
else
  [[ -x "$manager_dir/setup.sh" && -f "$manager_config" ]] || {
    echo "::error::Root manager setup or config is missing for: $ROOT_MANAGER"
    exit 1
  }
  "$manager_dir/setup.sh"
  kconfig="$KERNEL_SOURCE/drivers/kernelsu/Kconfig"
  [[ -f "$kconfig" ]] || {
    echo "::error::Root manager setup did not create drivers/kernelsu/Kconfig."
    exit 1
  }
  cp "$manager_config" "$ROOT_CONFIG"
  {
    printf '%s\n' 'CONFIG_KSU=y' 'CONFIG_KPROBES=y' \
      'CONFIG_HAVE_KPROBES=y' 'CONFIG_KPROBE_EVENTS=y'
    if grep -Eq '^[[:space:]]*config[[:space:]]+KSU_HOOK_TRACEPOINT([[:space:]]|$)' "$kconfig"; then
      printf 'CONFIG_KSU_HOOK_TRACEPOINT=y\n'
    fi
    if grep -Eq '^[[:space:]]*config[[:space:]]+KSU_MANUAL_HOOK([[:space:]]|$)' "$kconfig"; then
      printf 'CONFIG_KSU_MANUAL_HOOK=n\n'
    fi
  } >> "$ROOT_CONFIG"
fi

if [[ -n "${GITHUB_ENV:-}" ]]; then
  printf 'ROOT_CONFIG=%s\n' "$ROOT_CONFIG" >> "$GITHUB_ENV"
fi
