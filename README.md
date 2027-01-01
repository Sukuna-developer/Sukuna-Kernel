# Sukuna-Kernel

Modular Android 14 GKI 6.1 LTS builder for the Infinix Note 50s 5G+
(X6870, MediaTek MT6878). Each selected root-manager/SUSFS combination is built
in its own GitHub Actions matrix job and uploaded as a separate flashable
AnyKernel3 ZIP artifact.

The workflow builds the common GKI kernel and packages its kernel image. It does
not include Infinix's proprietary `vendor_dlkm` modules or device firmware.

## Run a build

Open **Actions → Sukuna Kernel Build → Run workflow** and select the desired
variants. The default uses Neutron Clang, FinaSU v2.3.0, full LTO, and no SUSFS.
Full LTO jobs free runner disk space and create a 16 GB swapfile before
compilation. `dwarves` is installed and `pahole --version` is checked before
building, while BTF remains enabled.

The `root_manager` input accepts `all`, `finasu`, `kernelsu`, `kernelsu-next`,
`kowx712-ksu`, `resukisu`, or `none`. `susfs_mode` accepts `off`, `on`, or
`both`. `both` builds separate `nosusfs` and `susfs` variants for each
root-manager selection; `none` is built without SUSFS because SUSFS requires a
root-manager integration.

Other inputs select LTO (`full`, `thin`, or `none`), compiler (`neutron-clang`
or `aosp-clang`), gaming tweaks, BORE, ZRAM compressor (`lz4` or `zstd`), MGLRU,
WireGuard, and NTFS3/exFAT support. Each successful job uploads its own artifact
and ZIP named:

```text
${KERNEL_NAME}-X6870-6.1-${ROOT_MANAGER}-${SUSFS_TAG}-${LTO_MODE}
${KERNEL_NAME}-X6870-6.1-${ROOT_MANAGER}-${SUSFS_TAG}-${LTO_MODE}-YYYYMMDD.zip
```

For example, `Sukuna-X6870-6.1-finasu-nosusfs-full` is a distinct artifact from
`Sukuna-X6870-6.1-finasu-susfs-full`. SUSFS and BORE are opt-in patches: each is
dry-run tested with fuzz allowance before application. An incompatible patch
logs a warning and the build continues with the stock feature disabled.

## Flashing

Download the artifact for the exact root-manager/SUSFS/LTO variant you intend
to use, transfer its ZIP to the device, and flash it using a compatible custom
recovery or the device's established AnyKernel3 installation method. Back up
the current boot image and verify a recovery/restore path before flashing.
Do not flash a ZIP built for another device or variant. The package does not
replace proprietary vendor modules or firmware; validate Bluetooth, Wi-Fi,
hotspot, and other device functionality after installation.

## Repository layout

```text
.github/workflows/build.yml   workflow inputs, variant matrix, build and upload
configs/                      shared X6870, gaming, ZRAM, MGLRU, network fragments
patches/.gitkeep              optional local patch directory
root_managers/
  finasu/                      FinaSU setup and config (v2.3.0)
  kernelsu/                    upstream KernelSU setup and config
  kernelsu-next/               KernelSU Next setup and config
  kowx712-ksu/                 KOWX712 KernelSU setup and config
  resukisu/                    ReSukiSU setup and config
scripts/                       toolchain, orchestration, config and packaging
susfs/                         isolated SUSFS patcher and kernel config fragment
```

Each root-manager folder owns its setup script and manager-specific Kconfig
fragment. The SUSFS patcher is isolated under `susfs/`; BORE patching is
implemented in `scripts/apply_bore.sh`. The shared X6870 fragment enforces
`CONFIG_MODVERSIONS=y`, `CONFIG_HZ_250=y`, `CONFIG_HZ=250`, and
`CONFIG_MODULES=y`. `UTS_RELEASE` is not branded with `-Sukuna` or `-dirty`;
branding is limited to the AnyKernel3 banner/installer and ZIP filename.

FinaSU builds pass the v2.3.0 expected size, hash, and preinit flags to kernel
`make`. Its config fragment also requests `CONFIG_HEADERS_INSTALL=y`; kernel
header installation itself is a Make target (`headers_install`), not a standard
Linux Kconfig symbol, so the kernel may discard that unknown config entry.
