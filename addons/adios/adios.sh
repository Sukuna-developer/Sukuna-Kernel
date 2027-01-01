#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../../scripts/common.sh"
enter_kernel_source

patch_file="${ADIOS_PATCH_FILE:-$BUILDER_ROOT/patches/adios.patch}"
if [[ ! -s "$patch_file" ]]; then
  if [[ -z "${ADIOS_PATCH_URL:-}" ]]; then
    echo "::warning::No in-tree Linux 6.1 ADIOS patch is available; keeping stock I/O scheduler."
    exit 0
  fi
  patch_file="$RUNNER_TEMP/adios.patch"
  if ! curl -fsSL "$ADIOS_PATCH_URL" -o "$patch_file"; then
    echo "::warning::Could not fetch ADIOS patch; keeping stock I/O scheduler."
    exit 0
  fi
fi

if patch --dry-run --batch --forward --fuzz=3 -p1 < "$patch_file"; then
  backup_root="$(mktemp -d "$RUNNER_TEMP/adios-backup.XXXXXX")"
  snapshot_patch_targets "$patch_file" "$backup_root/files" \
    "$backup_root/targets" "$backup_root/existing"
  if patch --batch --forward --fuzz=3 -p1 < "$patch_file"; then
    : > "$PATCH_STATE/adios"
  else
    restore_patch_targets "$backup_root/files" "$backup_root/targets" "$backup_root/existing"
    echo "::warning::ADIOS patch failed during apply; restored original sources."
  fi
  rm -rf "$backup_root"
else
  echo "::warning::ADIOS patch is incompatible with this 6.1 tree; using stock scheduler."
fi
[[ "$patch_file" != "$RUNNER_TEMP/adios.patch" ]] || rm -f "$patch_file"
