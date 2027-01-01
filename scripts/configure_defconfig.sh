#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"

LTO_MODE="${LTO_MODE:-full}"
ZRAM_COMPRESSOR="${ZRAM_COMPRESSOR:-lz4}"
TICK_RATE="${TICK_RATE:-250}"
ADDON_PROFILE="${ADDON_PROFILE:-KMI_Safe}"
selection="$RUNNER_TEMP/sukuna-selection.config"
mkdir -p "$KERNEL_OUTPUT"
enter_kernel_source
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

case "$TICK_RATE" in
  100|250|500|1000)
    printf 'CONFIG_HZ_%s=y\nCONFIG_HZ=%s\n' "$TICK_RATE" "$TICK_RATE" >> "$selection"
    for hz in 100 250 500 1000; do
      [[ "$hz" == "$TICK_RATE" ]] || printf 'CONFIG_HZ_%s=n\n' "$hz" >> "$selection"
    done
    ;;
  *)
    echo "::error::Unsupported TICK_RATE: $TICK_RATE"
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

if [[ "$ADDON_PROFILE" == "KMI_Safe" ]]; then
  :
elif [[ "$ADDON_PROFILE" == "Gaming_Performance" ]]; then
  printf 'CONFIG_CC_OPTIMIZE_FOR_PERFORMANCE=y\n' >> "$selection"
elif [[ "$ADDON_PROFILE" == "Experimental" ]]; then
  printf 'CONFIG_CC_OPTIMIZE_FOR_PERFORMANCE=y\n' >> "$selection"
else
  echo "::error::Unsupported ADDON_PROFILE: $ADDON_PROFILE"
  exit 1
fi

if [[ ! -f "$PATCH_STATE/bbr" && "$ADDON_PROFILE" == "KMI_Safe" ]]; then
  cat >> "$selection" <<'EOF'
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
if [[ "${ENABLE_DROIDSPACES:-true}" != "true" ]]; then
  cat >> "$selection" <<'EOF'
CONFIG_NAMESPACES=n
CONFIG_UTS_NS=n
CONFIG_IPC_NS=n
CONFIG_PID_NS=n
CONFIG_NET_NS=n
CONFIG_CGROUPS=n
CONFIG_SYSVIPC=n
CONFIG_POSIX_MQUEUE=n
CONFIG_TMPFS_POSIX_ACL=n
EOF
fi
if [[ "${ROOT_MANAGER:-finasu}" == "vanilla" ]]; then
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
fi

if [[ "${SUSFS_APPLIED:-false}" == "true" && -f "$PATCH_STATE/susfs" ]]; then
  cat "$BUILDER_ROOT/susfs/susfs.config" >> "$selection"
else
  printf '%s\n' \
    'CONFIG_KSU_SUSFS=n' \
    'CONFIG_KSU_HOOK_SUSFS_INLINE=n' >> "$selection"
fi
for addon in bore adios rekernel zram_multicomp droidspaces; do
  if [[ -f "$PATCH_STATE/$addon" && -f "$BUILDER_ROOT/addons/$addon/$addon.config" ]]; then
    cat "$BUILDER_ROOT/addons/$addon/$addon.config" >> "$selection"
  fi
done
if [[ -f "$PATCH_STATE/bbr" || "$ADDON_PROFILE" == "Gaming_Performance" ]]; then
  cat "$BUILDER_ROOT/addons/bbr/bbr.config" >> "$selection"
fi

touch .scmversion
sed -i 's/-dirty//g' scripts/setlocalversion
make O="$KERNEL_OUTPUT" ARCH=arm64 LLVM=1 LLVM_IAS=1 gki_defconfig
fragments=(
  "$BUILDER_ROOT/configs/x6870_kmi_safe.config"
  "$selection"
  "$BUILDER_ROOT/configs/zram.config"
)
if [[ "$ADDON_PROFILE" != "KMI_Safe" ]]; then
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
if [[ "${ENABLE_DROIDSPACES:-true}" == "true" ]]; then
  fragments+=("$BUILDER_ROOT/configs/droidspaces.config")
fi
scripts/kconfig/merge_config.sh -m -O "$KERNEL_OUTPUT" \
  "$KERNEL_OUTPUT/.config" "${fragments[@]}"
make O="$KERNEL_OUTPUT" ARCH=arm64 LLVM=1 LLVM_IAS=1 olddefconfig

config="$KERNEL_OUTPUT/.config"
for required in CONFIG_MODVERSIONS=y CONFIG_HZ_${TICK_RATE}=y CONFIG_HZ=$TICK_RATE CONFIG_MODULES=y; do
  grep -Fxq "$required" "$config" || {
    echo "::error::Required X6870 KMI option was not retained: $required"
    exit 1
  }
done
grep -Fxq 'CONFIG_DEBUG_INFO_BTF=y' "$config" || {
  echo "::error::CONFIG_DEBUG_INFO_BTF=y is required for the X6870 build."
  exit 1
}
if [[ "${ROOT_MANAGER:-finasu}" != "vanilla" ]]; then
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
