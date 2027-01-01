#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../../scripts/common.sh"
enter_kernel_source

patch_file="${REKERNEL_PATCH_FILE:-$BUILDER_ROOT/patches/rekernel.patch}"
if [[ ! -s "$patch_file" ]]; then
  if [[ -z "${REKERNEL_PATCH_URL:-}" ]]; then
    echo "::warning::No compatible Re:Kernel patch is available; retaining stock binder/signal hooks."
    exit 0
  fi
  patch_file="$RUNNER_TEMP/rekernel.patch"
  if ! curl -fsSL "$REKERNEL_PATCH_URL" -o "$patch_file"; then
    echo "::warning::Could not fetch Re:Kernel patch; retaining stock binder/signal hooks."
    exit 0
  fi
fi

if patch --dry-run --batch --forward --fuzz=3 -p1 < "$patch_file"; then
  backup_root="$(mktemp -d "$RUNNER_TEMP/rekernel-backup.XXXXXX")"
  snapshot_patch_targets "$patch_file" "$backup_root/files" \
    "$backup_root/targets" "$backup_root/existing"
  if patch --batch --forward --fuzz=3 -p1 < "$patch_file"; then
    : > "$PATCH_STATE/rekernel"
  else
    restore_patch_targets "$backup_root/files" "$backup_root/targets" "$backup_root/existing"
    echo "::warning::Re:Kernel patch failed during apply; restored original sources."
  fi
  rm -rf "$backup_root"
else
  echo "::warning::Re:Kernel patch is incompatible; keeping stock binder/signal hooks."
fi
[[ "$patch_file" != "$RUNNER_TEMP/rekernel.patch" ]] || rm -f "$patch_file"
