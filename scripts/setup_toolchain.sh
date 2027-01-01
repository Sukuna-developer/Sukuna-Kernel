#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"

COMPILER_TOOLCHAIN="${COMPILER_TOOLCHAIN:-neutron-clang}"
case "$COMPILER_TOOLCHAIN" in
  neutron-clang)
    ANT_DIR="$RUNNER_TEMP/antman"
    git clone --depth=1 https://github.com/Neutron-Toolchains/antman.git "$ANT_DIR"
    (
      cd "$ANT_DIR"
      bash antman -S=latest
    )
    CLANG_BIN="$(find "$ANT_DIR" -path '*/bin/clang' -executable -printf '%h\n' -quit)"
    if [[ -z "$CLANG_BIN" ]]; then
      CLANG_BIN="$(find "$RUNNER_TEMP" -path '*/bin/clang' -executable -printf '%h\n' -quit)"
    fi
    ;;
  aosp-clang)
    CLANG_BIN=""
    while IFS= read -r candidate; do
      if [[ -x "$candidate/clang" ]]; then
        CLANG_BIN="$candidate"
      fi
    done < <(find "$GKI_ROOT/prebuilts/clang/host/linux-x86" -mindepth 2 -maxdepth 2 -type d -name bin -print 2>/dev/null | sort -V)
    ;;
  *)
    echo "::error::Unsupported COMPILER_TOOLCHAIN: $COMPILER_TOOLCHAIN"
    exit 1
    ;;
esac

if [[ -z "$CLANG_BIN" || ! -x "$CLANG_BIN/clang" ]]; then
  echo "::error::Could not locate clang for $COMPILER_TOOLCHAIN."
  exit 1
fi

echo "$CLANG_BIN" >> "${GITHUB_PATH:-/dev/null}"
{
  echo "CLANG_BIN=$CLANG_BIN"
  echo "LLVM=1"
  echo "LLVM_IAS=1"
} >> "${GITHUB_ENV:-/dev/null}"
echo "Using $COMPILER_TOOLCHAIN at $CLANG_BIN"
