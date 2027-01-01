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
  "$BUILDER_ROOT/susfs/apply_susfs.sh"
else
  if [[ -n "${GITHUB_ENV:-}" ]]; then
    printf 'SUSFS_APPLIED=false\n' >> "$GITHUB_ENV"
  fi
fi

"$BUILDER_ROOT/scripts/apply_bore.sh"

for patch_file in "$BUILDER_ROOT"/patches/*.patch; do
  [[ -f "$patch_file" ]] || continue
  apply_patch_file "$patch_file" "Local $(basename "$patch_file")" || true
done

if [[ -n "${GITHUB_ENV:-}" ]]; then
  printf 'PATCH_STATE=%s\n' "$PATCH_STATE" >> "$GITHUB_ENV"
fi
