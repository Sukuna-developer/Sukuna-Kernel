#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"
enter_kernel_source

mkdir -p "$PATCH_STATE"
rm -f "$PATCH_STATE"/{bore,adios,rekernel,zram_multicomp,bbr,droidspaces}
for addon in bore adios rekernel zram_multicomp bbr droidspaces; do
  variable="ENABLE_${addon^^}"
  variable="${variable//-/_}"
  if [[ "${!variable:-false}" == "true" ]]; then
    "$BUILDER_ROOT/addons/$addon/$addon.sh"
  fi
done

if [[ -n "${GITHUB_ENV:-}" ]]; then
  for addon in bore adios rekernel zram_multicomp bbr droidspaces; do
    key="ADDON_${addon^^}_APPLIED"
    key="${key//-/_}"
    if [[ -f "$PATCH_STATE/$addon" ]]; then
      printf '%s=true\n' "$key" >> "$GITHUB_ENV"
    else
      printf '%s=false\n' "$key" >> "$GITHUB_ENV"
    fi
  done
fi
