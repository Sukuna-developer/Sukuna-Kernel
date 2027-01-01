#!/usr/bin/env bash
set -euo pipefail

BUILDER_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GKI_ROOT="${GKI_ROOT:-$BUILDER_ROOT/gki-kernel}"
KERNEL_DIR="${KERNEL_DIR:-${KERNEL_SOURCE:-$GKI_ROOT/common}}"
KERNEL_SOURCE="$KERNEL_DIR"
KERNEL_OUTPUT="${KERNEL_OUTPUT:-$GKI_ROOT/out-x6870}"
RUNNER_TEMP="${RUNNER_TEMP:-${TMPDIR:-/tmp}}"
ROOT_CONFIG="${ROOT_CONFIG:-$RUNNER_TEMP/sukuna-root.config}"
PATCH_STATE="${PATCH_STATE:-$RUNNER_TEMP/sukuna-patch-state}"

enter_kernel_source() {
  if [[ ! -d "$KERNEL_DIR/drivers" ]]; then
    echo "::error::Kernel source directory is missing drivers/: $KERNEL_DIR"
    return 1
  fi
  cd "$KERNEL_DIR"
}

snapshot_patch_targets() {
  local patch_file="$1"
  local backup_root="$2"
  local targets_file="$3"
  local existing_file="$4"
  python3 - "$patch_file" "$targets_file" <<'PY'
import pathlib
import sys

patch_file, output_file = map(pathlib.Path, sys.argv[1:])
targets = set()
for line in patch_file.read_text(errors="replace").splitlines():
    if not (line.startswith("--- ") or line.startswith("+++ ")):
        continue
    name = line[4:].split("\t", 1)[0].split(" ", 1)[0]
    if name == "/dev/null":
        continue
    if name.startswith(("a/", "b/")):
        name = name[2:]
    path = pathlib.PurePosixPath(name)
    if path.is_absolute() or ".." in path.parts:
        raise SystemExit(f"Unsafe patch target path: {name}")
    targets.add(path.as_posix())
output_file.write_text("".join(f"{name}\n" for name in sorted(targets)))
PY
  : > "$existing_file"
  while IFS= read -r target; do
    [[ -n "$target" ]] || continue
    if [[ -e "$KERNEL_SOURCE/$target" || -L "$KERNEL_SOURCE/$target" ]]; then
      mkdir -p "$backup_root/$(dirname "$target")"
      cp -a -- "$KERNEL_SOURCE/$target" "$backup_root/$target"
      printf '%s\n' "$target" >> "$existing_file"
    fi
  done < "$targets_file"
}

restore_patch_targets() {
  local backup_root="$1"
  local targets_file="$2"
  local existing_file="$3"
  while IFS= read -r target; do
    [[ -n "$target" ]] || continue
    rm -f -- "$KERNEL_SOURCE/$target" "$KERNEL_SOURCE/$target.rej" \
      "$KERNEL_SOURCE/$target.orig"
  done < "$targets_file"
  while IFS= read -r target; do
    [[ -n "$target" ]] || continue
    mkdir -p "$KERNEL_SOURCE/$(dirname "$target")"
    cp -a -- "$backup_root/$target" "$KERNEL_SOURCE/$target"
  done < "$existing_file"
}
