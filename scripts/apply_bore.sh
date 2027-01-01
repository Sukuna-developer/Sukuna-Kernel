#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"

export BORE_APPLIED=false
rm -f "$PATCH_STATE/bore"
if [[ "${ENABLE_BORE_SCHEDULER:-false}" != "true" ]]; then
  if [[ -n "${GITHUB_ENV:-}" ]]; then
    printf 'BORE_APPLIED=false\n' >> "$GITHUB_ENV"
  fi
  exit 0
fi

bore_patch="$RUNNER_TEMP/bore-linux-6.1.patch"
if ! curl -fsSL \
  https://raw.githubusercontent.com/firelzrd/bore-scheduler/main/patches/legacy/linux-6.1-bore/0001-linux6.1.y-bore5.1.0.patch \
  -o "$bore_patch"; then
  echo "::warning::Could not fetch the Linux 6.1 BORE patch; using the stock scheduler."
elif (cd "$KERNEL_SOURCE" && patch --dry-run --batch --forward --fuzz=3 -p1 < "$bore_patch"); then
  backup_root="$(mktemp -d "$RUNNER_TEMP/bore-backup.XXXXXX")"
  targets_file="$backup_root/targets"
  existing_file="$backup_root/existing"
  snapshot_patch_targets "$bore_patch" "$backup_root/files" "$targets_file" "$existing_file"
  if (cd "$KERNEL_SOURCE" && patch --batch --forward --fuzz=3 -p1 < "$bore_patch"); then
    : > "$PATCH_STATE/bore"
    export BORE_APPLIED=true
  else
    restore_patch_targets "$backup_root/files" "$targets_file" "$existing_file"
    echo "::warning::BORE apply failed after dry-run; using the stock scheduler."
  fi
  rm -rf "$backup_root"
else
  echo "::warning::BORE patch is incompatible; using the stock scheduler."
fi
rm -f "$bore_patch"
if [[ -n "${GITHUB_ENV:-}" ]]; then
  printf 'BORE_APPLIED=%s\n' "$BORE_APPLIED" >> "$GITHUB_ENV"
fi
