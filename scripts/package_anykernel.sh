#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"

KERNEL_NAME="${KERNEL_NAME:-Sukuna}"
ROOT_MANAGER="${ROOT_MANAGER:-finasu}"
SUSFS_TAG="${SUSFS_TAG:-nosusfs}"
LTO_MODE="${LTO_MODE:-full}"
anykernel_dir="$BUILDER_ROOT/AnyKernel3"
image="$KERNEL_OUTPUT/arch/arm64/boot/Image"

[[ "$KERNEL_NAME" =~ ^[A-Za-z0-9._-]+$ ]] || {
  echo "::error::Invalid KERNEL_NAME."
  exit 1
}
[[ -f "$image" ]] || {
  echo "::error::Kernel image not found at $image."
  exit 1
}
git clone --depth=1 --branch gki-2.0 \
  https://github.com/Andrews571/AnyKernel3-SAGA.git "$anykernel_dir"

python3 - "$anykernel_dir" "$KERNEL_NAME" <<'PY'
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
name = sys.argv[2]
script = root / "anykernel.sh"
text = script.read_text()
text, replacements = re.subn(
    r"(?m)^kernel\.string=.*$",
    f"kernel.string={name} Kernel (6.1 LTS) for X6870",
    text,
)
if replacements != 1:
    raise SystemExit("Expected exactly one kernel.string entry in anykernel.sh")
text = text.replace("SAGA", name).replace("Sukuna", name)
script.write_text(text)
(root / "banner").write_text(
    f"{name} Kernel (6.1 LTS) for Infinix Note 50s 5G+ (X6870)\n"
)
PY

if [[ -f "$KERNEL_OUTPUT/arch/arm64/boot/Image.lz4" ]]; then
  cp "$KERNEL_OUTPUT/arch/arm64/boot/Image.lz4" "$anykernel_dir/Image.lz4"
else
  lz4 -l -12 --favor-decSpeed "$image" "$anykernel_dir/Image.lz4"
fi

zip_name="${KERNEL_NAME}-X6870-6.1-${ROOT_MANAGER}-${SUSFS_TAG}-${LTO_MODE}-$(date +%Y%m%d).zip"
(cd "$anykernel_dir" && zip -qr9 "$BUILDER_ROOT/$zip_name" . \
  -x '*.git*' '*.github*' '*.md' 'LICENSE')
if [[ -n "${GITHUB_ENV:-}" ]]; then
  printf 'ZIP_NAME=%s\n' "$zip_name" >> "$GITHUB_ENV"
fi
echo "Created $zip_name"
