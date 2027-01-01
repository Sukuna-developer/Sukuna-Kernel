#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"

COMPILER_TOOLCHAIN="${COMPILER_TOOLCHAIN:-neutron-clang}"
toolchain_root="$RUNNER_TEMP/toolchains"
mkdir -p "$toolchain_root"

locate_clang() {
  local root="$1"
  find "$root" -path '*/bin/clang' -executable -printf '%h\n' -quit 2>/dev/null || true
}

setup_neutron() {
  local ant_dir="$toolchain_root/antman"
  rm -rf "$ant_dir"
  git clone --depth=1 https://github.com/Neutron-Toolchains/antman.git "$ant_dir" || return 1
  (cd "$ant_dir" && bash antman -S=latest) || return 1
  CLANG_BIN="$(locate_clang "$ant_dir")"
  [[ -n "$CLANG_BIN" ]] || CLANG_BIN="$(locate_clang "$RUNNER_TEMP")"
  [[ -n "$CLANG_BIN" && -x "$CLANG_BIN/clang" ]]
}

setup_aosp() {
  CLANG_BIN=""
  while IFS= read -r candidate; do
    if [[ -x "$candidate/clang" ]]; then
      CLANG_BIN="$candidate"
    fi
  done < <(find "$GKI_ROOT/prebuilts/clang/host/linux-x86" \
    -mindepth 2 -maxdepth 2 -type d -name bin -print 2>/dev/null | sort -V)
  [[ -n "$CLANG_BIN" && -x "$CLANG_BIN/clang" ]]
}

setup_greenforce() {
  local install_dir="$toolchain_root/greenforce"
  local installer="$toolchain_root/greenforce-get-clang.sh"
  mkdir -p "$install_dir"
  curl -fsSL https://raw.githubusercontent.com/greenforce-project/greenforce_clang/main/get_clang.sh \
    -o "$installer" || return 1
  (cd "$install_dir" && bash "$installer") || return 1
  CLANG_BIN="$(locate_clang "$install_dir")"
  [[ -n "$CLANG_BIN" && -x "$CLANG_BIN/clang" ]]
}

setup_weebx() {
  local install_dir="$toolchain_root/weebx"
  local archive="$toolchain_root/weebx-clang.tar.gz"
  local download_url
  download_url="$(curl -fsSL https://raw.githubusercontent.com/XSans0/WeebX-Clang/main/main/link.txt)" || return 1
  [[ "$download_url" == https://* ]] || return 1
  mkdir -p "$install_dir"
  curl -fsSL "$download_url" -o "$archive" || return 1
  tar -xf "$archive" -C "$install_dir" || return 1
  CLANG_BIN="$(locate_clang "$install_dir")"
  [[ -n "$CLANG_BIN" && -x "$CLANG_BIN/clang" ]]
}

setup_zyc() {
  local install_dir="$toolchain_root/zyc"
  rm -rf "$install_dir"
  git clone --depth=1 https://github.com/IsHacker-kernel/toolchain_zyc_clang.git "$install_dir" || return 1
  CLANG_BIN="$(locate_clang "$install_dir")"
  [[ -n "$CLANG_BIN" && -x "$CLANG_BIN/clang" ]]
}

case "$COMPILER_TOOLCHAIN" in
  neutron-clang) setup_neutron || CLANG_BIN="" ;;
  aosp-clang) setup_aosp || CLANG_BIN="" ;;
  greenforce-clang) setup_greenforce || CLANG_BIN="" ;;
  weebx-clang) setup_weebx || CLANG_BIN="" ;;
  zyc-clang) setup_zyc || CLANG_BIN="" ;;
  *)
    echo "::error::Unsupported COMPILER_TOOLCHAIN: $COMPILER_TOOLCHAIN"
    exit 1
    ;;
esac

if [[ -z "${CLANG_BIN:-}" || ! -x "$CLANG_BIN/clang" ]]; then
  echo "::warning::Could not install $COMPILER_TOOLCHAIN; falling back to Neutron Clang."
  setup_neutron || CLANG_BIN=""
fi
if [[ -z "${CLANG_BIN:-}" || ! -x "$CLANG_BIN/clang" ]]; then
  echo "::warning::Neutron Clang unavailable; trying synced AOSP Clang."
  setup_aosp || CLANG_BIN=""
fi
if [[ -z "${CLANG_BIN:-}" || ! -x "$CLANG_BIN/clang" ]]; then
  echo "::error::No requested or fallback Clang toolchain is available."
  exit 1
fi

echo "$CLANG_BIN" >> "${GITHUB_PATH:-/dev/null}"
{
  echo "CLANG_BIN=$CLANG_BIN"
  echo "LLVM=1"
  echo "LLVM_IAS=1"
} >> "${GITHUB_ENV:-/dev/null}"
echo "Using clang at $CLANG_BIN"
