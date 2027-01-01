#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../../scripts/common.sh"
enter_kernel_source

patch_file="$RUNNER_TEMP/bore-linux-6.1.patch"
if ! curl -fsSL \
  https://raw.githubusercontent.com/firelzrd/bore-scheduler/main/patches/legacy/linux-6.1-bore/0001-linux6.1.y-bore5.1.0.patch \
  -o "$patch_file"; then
  echo "::warning::Could not fetch BORE patch; using stock scheduler."
  exit 0
fi

if patch --dry-run --batch --forward --fuzz=3 -p1 < "$patch_file"; then
  backup_root="$(mktemp -d "$RUNNER_TEMP/bore-backup.XXXXXX")"
  snapshot_patch_targets "$patch_file" "$backup_root/files" \
    "$backup_root/targets" "$backup_root/existing"
  if patch --batch --forward --fuzz=3 -p1 < "$patch_file"; then
    : > "$PATCH_STATE/bore"
  else
    restore_patch_targets "$backup_root/files" "$backup_root/targets" "$backup_root/existing"
    echo "::warning::BORE patch failed during apply; restored original sources."
  fi
  rm -rf "$backup_root"
else
  echo "::warning::BORE patch is incompatible; using stock scheduler."
fi
rm -f "$patch_file"
