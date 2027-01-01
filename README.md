# Sukuna-Kernel

Modular direct-`make` builder for an Android 14 GKI 6.1 kernel targeting the
Infinix Note 50s 5G+ (X6870), MediaTek Dimensity 7300 Ultimate / MT6878.

The workflow builds the common GKI kernel with LLVM and packages the resulting
kernel image as an AnyKernel3 flashable ZIP. It does not include Infinix's
proprietary `vendor_dlkm` modules or device firmware.

## Build

Open **Actions → Sukuna Kernel Build → Run workflow** and select the toolchain,
root manager, LTO mode, and optional features. The defaults use Neutron Clang,
FinaSU v2.3.0, full LTO, and keep SUSFS and BORE disabled. `aosp-clang` is
available when the synced source checkout contains an AOSP Clang prebuilt.

The workflow syncs `common-android14-6.1-lts`, installs the selected LLVM
toolchain, applies compatible optional patches, merges config fragments, then
runs `make ARCH=arm64 LLVM=1 LLVM_IAS=1` from `gki-kernel/common`. Build output
is uploaded as a ZIP artifact named for the selected kernel.

## Configuration options

| Workflow input | Choices / behavior |
| --- | --- |
| `kernel_name` | Branding in AnyKernel3's banner, installer text, and ZIP filename |
| `root_manager` | `finasu`, `resukisu`, `kernelsu-next`, or `none` |
| `enable_susfs` | Apply SUSFS only when its patch cleanly applies |
| `lto_mode` | `full`, `thin`, or `none` |
| `compiler_toolchain` | `neutron-clang` or `aosp-clang` |
| `enable_gaming_tweaks` | Performance optimization and BBR/FQ networking options |
| `enable_bore_scheduler` | Apply the optional BORE scheduler patch (off by default) |
| `zram_compressor` | Default compressor: `lz4` or `zstd` |
| `enable_mglru` | Enable multi-generation LRU |
| `enable_wireguard` | Enable WireGuard |
| `enable_usb_storage_fs` | Enable NTFS3 and exFAT |

Configuration fragments live in `configs/`; build orchestration is split into
the scripts under `scripts/`. Patch application uses a zero-fuzz dry run and
skips incompatible optional patches with a warning.

## Compatibility notes

The base fragment preserves `CONFIG_MODVERSIONS=y`, `CONFIG_HZ_250=y`,
`CONFIG_HZ=250`, and `CONFIG_MODULES=y`. The build does not put kernel branding
in `CONFIG_LOCALVERSION`; branding is applied only to the AnyKernel3 package.
It also suppresses SCM `-dirty` suffixes in the build tree. These choices aim
to preserve the GKI release/KMI identity expected by external vendor modules,
but do not guarantee compatibility: validate Bluetooth, Wi-Fi, hotspot, and
other `vendor_dlkm` modules on the target firmware before daily use.

SUSFS and BORE modify kernel sources and are opt-in. SUSFS is skipped when its
patch is incompatible with the selected GKI revision. Root-manager support
changes kernel behavior and should be used only on devices you own or
administer. The output ZIP is intended for recovery/AnyKernel3 installation;
keep a known-good boot image and recovery method before flashing.

## Repository layout

```text
.github/workflows/build.yml   workflow inputs and build stages
configs/                      modular kernel config fragments
patches/                      optional local patches
scripts/                      toolchain, root, patch, config, and package steps
```