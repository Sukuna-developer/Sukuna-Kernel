#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../scripts/common.sh"
enter_kernel_source

export SUSFS_APPLIED=false
rm -f "$PATCH_STATE/susfs"
if [[ -n "${GITHUB_ENV:-}" ]]; then
  printf 'SUSFS_APPLIED=false\n' >> "$GITHUB_ENV"
fi
susfs_dir="$RUNNER_TEMP/susfs4ksu"
if ! git clone --depth=1 --branch gki-android14-6.1 \
  https://gitlab.com/simonpunk/susfs4ksu.git "$susfs_dir"; then
  echo "::warning::Could not fetch SUSFS; continuing without it."
  exit 0
fi

susfs_patch="$susfs_dir/kernel_patches/50_add_susfs_in_gki-android14-6.1.patch"
[[ -f "$susfs_patch" ]] || {
  echo "::warning::SUSFS patch is missing; continuing without SUSFS."
  rm -rf "$susfs_dir"
  exit 0
}

if ! patch --dry-run --batch --forward --fuzz=3 -p1 < "$susfs_patch"; then
  echo "::warning::SUSFS patch is incompatible; continuing with the clean kernel tree."
  rm -rf "$susfs_dir"
  exit 0
fi

backup_root="$(mktemp -d "$RUNNER_TEMP/susfs-backup.XXXXXX")"
targets_file="$backup_root/targets"
existing_file="$backup_root/existing"
snapshot_patch_targets "$susfs_patch" "$backup_root/files" "$targets_file" "$existing_file"
before_list="$RUNNER_TEMP/susfs-before"
after_list="$RUNNER_TEMP/susfs-after"
find fs include/linux -type f -print | sort > "$before_list"
cp -an "$susfs_dir/kernel_patches/fs/." fs/
cp -an "$susfs_dir/kernel_patches/include/linux/." include/linux/
find fs include/linux -type f -print | sort > "$after_list"
if patch --batch --forward --fuzz=3 -p1 < "$susfs_patch"; then
  : > "$PATCH_STATE/susfs"
  export SUSFS_APPLIED=true
else
  restore_patch_targets "$backup_root/files" "$targets_file" "$existing_file"
  comm -13 "$before_list" "$after_list" | while IFS= read -r file; do
    rm -f -- "$KERNEL_SOURCE/$file"
  done
  echo "::warning::SUSFS apply failed after dry-run; removed copied files and skipped it."
fi
rm -f "$before_list" "$after_list"
rm -rf "$backup_root"
rm -rf "$susfs_dir"
if [[ -n "${GITHUB_ENV:-}" ]]; then
  printf 'SUSFS_APPLIED=%s\n' "$SUSFS_APPLIED" >> "$GITHUB_ENV"
fi
