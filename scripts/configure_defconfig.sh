#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"

LTO_MODE="${LTO_MODE:-full}"
ZRAM_COMPRESSOR="${ZRAM_COMPRESSOR:-lz4}"
selection="$RUNNER_TEMP/sukuna-selection.config"
mkdir -p "$KERNEL_OUTPUT"
cd "$KERNEL_SOURCE"
printf '%s\n' \
  'CONFIG_TCP_CONG_HTCP=n' \
  'CONFIG_TCP_CONG_BIC=n' \
  'CONFIG_TCP_CONG_WESTWOOD=n' > "$selection"

case "$LTO_MODE" in
  full)
    printf '%s\n' 'CONFIG_LTO_CLANG_FULL=y' 'CONFIG_LTO_CLANG_THIN=n' 'CONFIG_LTO_NONE=n' >> "$selection"
    ;;
  thin)
    printf '%s\n' 'CONFIG_LTO_CLANG_FULL=n' 'CONFIG_LTO_CLANG_THIN=y' 'CONFIG_LTO_NONE=n' >> "$selection"
    ;;
  none)
    printf '%s\n' 'CONFIG_LTO_CLANG_FULL=n' 'CONFIG_LTO_CLANG_THIN=n' 'CONFIG_LTO_NONE=y' >> "$selection"
    ;;
  *)
    echo "::error::Unsupported LTO_MODE: $LTO_MODE"
    exit 1
    ;;
esac

case "$ZRAM_COMPRESSOR" in
  lz4)
    printf '%s\n' 'CONFIG_ZRAM_DEF_COMP_LZ4=y' 'CONFIG_ZRAM_DEF_COMP_ZSTD=n' >> "$selection"
    ;;
  zstd)
    printf '%s\n' 'CONFIG_ZRAM_DEF_COMP_LZ4=n' 'CONFIG_ZRAM_DEF_COMP_ZSTD=y' >> "$selection"
    ;;
  *)
    echo "::error::Unsupported ZRAM_COMPRESSOR: $ZRAM_COMPRESSOR"
    exit 1
    ;;
esac

if [[ "${ENABLE_GAMING_TWEAKS:-true}" != "true" ]]; then
  cat >> "$selection" <<'EOF'
CONFIG_CC_OPTIMIZE_FOR_PERFORMANCE=n
CONFIG_TCP_CONG_BBR=n
CONFIG_DEFAULT_BBR=n
CONFIG_NET_SCH_FQ_CODEL=n
CONFIG_NET_SCH_FQ=n
EOF
fi
if [[ "${ENABLE_MGLRU:-true}" != "true" ]]; then
  printf '%s\n' 'CONFIG_LRU_GEN=n' 'CONFIG_LRU_GEN_ENABLED=n' >> "$selection"
fi
if [[ "${ENABLE_WIREGUARD:-true}" != "true" ]]; then
  printf 'CONFIG_WIREGUARD=n\n' >> "$selection"
fi
if [[ "${ENABLE_USB_STORAGE_FS:-false}" != "true" ]]; then
  printf '%s\n' 'CONFIG_NTFS3_FS=n' 'CONFIG_EXFAT_FS=n' >> "$selection"
fi
if [[ "${ROOT_MANAGER:-finasu}" == "none" ]]; then
  printf '%s\n' \
    'CONFIG_KSU=n' \
    'CONFIG_KSU_SUSFS=n' \
    'CONFIG_KSU_HOOK_SUSFS_INLINE=n' >> "$selection"
else
  [[ -f "$ROOT_CONFIG" ]] || {
    echo "::error::Root manager config fragment is missing: $ROOT_CONFIG"
    exit 1
  }
  cat "$ROOT_CONFIG" >> "$selection"
  if [[ "${ROOT_MANAGER:-finasu}" == "finasu" ]]; then
    printf '%s\n' \
      'CONFIG_KSU=y' \
      'CONFIG_KPROBES=y' \
      'CONFIG_EXT4_FS=y' >> "$selection"
  fi
fi

if [[ -f "$PATCH_STATE/susfs" ]]; then
  cat >> "$selection" <<'EOF'
CONFIG_KSU_SUSFS=y
CONFIG_KSU_SUSFS_SUS_PATH=y
CONFIG_KSU_SUSFS_SUS_MOUNT=y
CONFIG_KSU_SUSFS_SUS_KSTAT=y
CONFIG_KSU_SUSFS_SUS_OVERLAYFS=y
CONFIG_KSU_SUSFS_TRY_UMOUNT=y
CONFIG_KSU_SUSFS_SPOOF_UNAME=y
CONFIG_KSU_SUSFS_ENABLE_LOG=y
CONFIG_KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS=y
CONFIG_KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG=y
EOF
else
  printf '%s\n' \
    'CONFIG_KSU_SUSFS=n' \
    'CONFIG_KSU_HOOK_SUSFS_INLINE=n' >> "$selection"
fi
if [[ -f "$PATCH_STATE/bore" ]]; then
  printf 'CONFIG_SCHED_BORE=y\n' >> "$selection"
else
  printf 'CONFIG_SCHED_BORE=n\n' >> "$selection"
fi

touch .scmversion
sed -i 's/-dirty//g' scripts/setlocalversion
make O="$KERNEL_OUTPUT" ARCH=arm64 LLVM=1 LLVM_IAS=1 gki_defconfig
fragments=(
  "$BUILDER_ROOT/configs/x6870_kmi_safe.config"
  "$selection"
  "$BUILDER_ROOT/configs/zram.config"
)
if [[ "${ENABLE_GAMING_TWEAKS:-true}" == "true" ]]; then
  fragments+=("$BUILDER_ROOT/configs/gaming.config")
fi
if [[ "${ENABLE_MGLRU:-true}" == "true" ]]; then
  fragments+=("$BUILDER_ROOT/configs/mglru.config")
fi
if [[ "${ENABLE_WIREGUARD:-true}" == "true" ]]; then
  fragments+=("$BUILDER_ROOT/configs/wireguard.config")
fi
if [[ "${ENABLE_USB_STORAGE_FS:-false}" == "true" ]]; then
  fragments+=("$BUILDER_ROOT/configs/usb_fs.config")
fi
scripts/kconfig/merge_config.sh -m -O "$KERNEL_OUTPUT" \
  "$KERNEL_OUTPUT/.config" "${fragments[@]}"
make O="$KERNEL_OUTPUT" ARCH=arm64 LLVM=1 LLVM_IAS=1 olddefconfig

config="$KERNEL_OUTPUT/.config"
for required in CONFIG_MODVERSIONS=y CONFIG_HZ_250=y CONFIG_HZ=250 CONFIG_MODULES=y; do
  grep -Fxq "$required" "$config" || {
    echo "::error::Required X6870 KMI option was not retained: $required"
    exit 1
  }
done
grep -Fxq 'CONFIG_DEBUG_INFO_BTF=y' "$config" || {
  echo "::error::CONFIG_DEBUG_INFO_BTF=y is required for the X6870 build."
  exit 1
}
if [[ "${ROOT_MANAGER:-finasu}" != "none" ]]; then
  for required in CONFIG_KSU=y CONFIG_KPROBES=y CONFIG_HAVE_KPROBES=y CONFIG_KPROBE_EVENTS=y; do
    grep -Fxq "$required" "$config" || {
      echo "::error::Required root/Kprobes option was not retained: $required"
      exit 1
    }
  done
fi
if [[ "${ROOT_MANAGER:-finasu}" == "finasu" ]]; then
  for required in CONFIG_KSU=y CONFIG_KPROBES=y CONFIG_EXT4_FS=y; do
    grep -Fxq "$required" "$config" || {
      echo "::error::Required FinaSU option was not retained: $required"
      exit 1
    }
  done
fi

if [[ -n "${GITHUB_ENV:-}" ]]; then
  printf 'KERNEL_OUTPUT=%s\n' "$KERNEL_OUTPUT" >> "$GITHUB_ENV"
fi
