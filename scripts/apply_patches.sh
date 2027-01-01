#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"

mkdir -p "$PATCH_STATE"
rm -f "$PATCH_STATE/susfs" "$PATCH_STATE/bore" "$PATCH_STATE/applied"
cd "$KERNEL_SOURCE"

apply_patch_file() {
  local patch_file="$1"
  local label="$2"
  if patch --dry-run --batch --forward --fuzz=0 -p1 < "$patch_file"; then
    patch --batch --forward --fuzz=0 -p1 < "$patch_file"
    echo "$label" >> "$PATCH_STATE/applied"
    return 0
  fi
  echo "::warning::$label patch conflicts with this GKI tree; skipping it."
  return 1
}

if [[ "${ENABLE_SUSFS:-false}" == "true" && "${ROOT_MANAGER:-none}" != "none" ]]; then
  susfs_dir="$RUNNER_TEMP/susfs4ksu"
  if git clone --depth=1 --branch gki-android14-6.1 \
    https://gitlab.com/simonpunk/susfs4ksu.git "$susfs_dir"; then
    susfs_patch="$susfs_dir/kernel_patches/50_add_susfs_in_gki-android14-6.1.patch"
    if [[ -f "$susfs_patch" ]]; then
      before_list="$RUNNER_TEMP/susfs-before"
      after_list="$RUNNER_TEMP/susfs-after"
      (cd "$KERNEL_SOURCE" && find fs include/linux -type f -print | sort) > "$before_list"
      cp -an "$susfs_dir/kernel_patches/fs/." fs/
      cp -an "$susfs_dir/kernel_patches/include/linux/." include/linux/
      (cd "$KERNEL_SOURCE" && find fs include/linux -type f -print | sort) > "$after_list"
      if apply_patch_file "$susfs_patch" susfs; then
        : > "$PATCH_STATE/susfs"
      else
        comm -13 "$before_list" "$after_list" | while IFS= read -r file; do
          rm -f -- "$KERNEL_SOURCE/$file"
        done
      fi
      rm -f "$before_list" "$after_list"
    else
      echo "::warning::SUSFS patch is missing; skipping SUSFS."
    fi
    rm -rf "$susfs_dir"
  else
    echo "::warning::Could not fetch SUSFS; continuing without it."
  fi
fi

if [[ "${ENABLE_BORE_SCHEDULER:-false}" == "true" ]]; then
  bore_patch="$RUNNER_TEMP/bore-linux-6.1.patch"
  if curl -fsSL \
    https://raw.githubusercontent.com/firelzrd/bore-scheduler/main/patches/legacy/linux-6.1-bore/0001-linux6.1.y-bore5.1.0.patch \
    -o "$bore_patch"; then
    if apply_patch_file "$bore_patch" bore; then
      : > "$PATCH_STATE/bore"
    fi
    rm -f "$bore_patch"
  else
    echo "::warning::Could not fetch the Linux 6.1 BORE patch; skipping BORE."
  fi
fi

for patch_file in "$BUILDER_ROOT"/patches/*.patch; do
  [[ -f "$patch_file" ]] || continue
  apply_patch_file "$patch_file" "Local $(basename "$patch_file")" || true
done

if [[ -n "${GITHUB_ENV:-}" ]]; then
  printf 'PATCH_STATE=%s\n' "$PATCH_STATE" >> "$GITHUB_ENV"
fi
