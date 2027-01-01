# Sukuna-Kernel

Modular Android 14 GKI 6.1 LTS builder for the Infinix Note 50s 5G+
(X6870, MediaTek MT6878). Each root-manager/SUSFS combination is a separate
matrix job and, outside Dry Run mode, produces its own AnyKernel3 ZIP artifact.
The image package does not include proprietary `vendor_dlkm` modules or device
firmware.

## Workflow options

Run **Actions → Sukuna Kernel Build → Run workflow** and select:

| Input | Options / behavior |
| --- | --- |
| `kernel_name` | Package branding; default `Sukuna` |
| `compiler_toolchain` | `neutron-clang`, `aosp-clang`, `greenforce-clang`, `weebx-clang`, `zyc-clang`; unavailable mirrors fall back to Neutron, then AOSP |
| `lto_mode` | `thin` (default), `full`, or `none`; full LTO prepares 16 GB at `/swapfile_lto`, never the runner's `/swapfile` |
| `tick_rate` | 250 Hz default for X6870 vendor KMI safety; optional 100, 500, or 1000 Hz |
| `root_manager` | `all`, FinaSU v2.3.0, KernelSU, KernelSU Next, KOWX712 KernelSU, ReSukiSU, SukiSU Ultra, or `vanilla` |
| `susfs_mode` | `off`, `on`, or `both`; vanilla variants do not enable SUSFS |
| `addon_profile` | `KMI_Safe`, `Gaming_Performance`, or `Experimental` |
| Optional add-ons | BORE, ADIOS, Re:Kernel, ZRAM multi-compressor; MGLRU, WireGuard, USB filesystems, and Droidspaces can be independently selected |
| `zram_compressor` | `lz4` or `zstd` |
| `run_mode` | `Build` uploads artifacts, `Dry Run` runs setup/patch/defconfig validation only, `Release` also publishes successful ZIPs |
| `changelog` | Optional maintainer note added to GitHub Release and Telegram message |

`all` expands to the six root managers and vanilla. `susfs_mode: both` creates
`nosusfs` and `susfs` jobs for root-manager variants; vanilla is always built
without SUSFS. Matrix execution is capped at three concurrent jobs. All 18
workflow inputs remain user-selectable.

Full LTO frees runner disk space and creates a 16 GB `/swapfile_lto`. `dwarves`
is installed and `pahole --version` is checked before compilation so BTF stays
enabled. `ccache` is cached by GKI version, compiler, root manager, SUSFS,
profile, and LTO mode with a 900 MB cap.

## Add-on and patch behavior

Scripts and configs are isolated in `addons/<name>/`. The prepare-matrix job
checks addon modules before it emits build variants. BORE uses its Linux 6.1
patch and dry-run validation. ADIOS and Re:Kernel patches are only applied when
a compatible local patch (`patches/adios.patch` or `patches/rekernel.patch`)
is supplied; optional repository variables `ADIOS_PATCH_URL` and
`REKERNEL_PATCH_URL` can point at reviewed patch files. The currently discoverable ADIOS
project is an out-of-tree scheduler for a different kernel version, so it is
not applied blindly to this GKI tree. All patchers test first with
`patch --dry-run --batch --forward --fuzz=3 -p1`; failed applications restore
their target files and continue with the stock kernel behavior.

`Droidspaces` enables namespace, cgroup, SysV IPC, POSIX message queue, and
TMPFS ACL config options for container/chroot use. `Gaming_Performance` selects
the performance and BBR/FQ networking profile; `KMI_Safe` avoids profile-level
performance changes. `Experimental` opts into the experimental profile while
individual patch add-ons remain opt-in.

## Artifacts, release, and notifications

Successful variants upload separate ZIP artifacts named
`${KERNEL_NAME}-X6870-6.1-${ROOT_MANAGER}-${SUSFS_TAG}-${LTO_MODE}`. Release mode
downloads available variant artifacts, adds kernel/compiler/LTO/tick/profile
details and recent commits to generated notes, appends the optional changelog,
and creates or updates the run's GitHub Release.

The `diagnose` job summarizes variant outcomes and distinguishes isolated
root-manager failures when a vanilla variant succeeded. Telegram notification
is optional: configure repository secret `TELEGRAM_BOT_TOKEN` and either
repository variable `TELEGRAM_CHAT_ID` or secret `TELEGRAM_CHAT_ID`. Without
both values, notification is skipped.

## Flashing and compatibility

Download the exact variant artifact, copy its ZIP to the device, and flash via
a compatible custom recovery or established AnyKernel3 installation method.
Back up the current boot image and confirm a recovery/restore path first. Never
flash a package built for another device or configuration. Validate Bluetooth,
Wi-Fi, hotspot, and other device functions after flashing.

The shared X6870 config preserves `CONFIG_MODVERSIONS=y` and
`CONFIG_MODULES=y`; 250 Hz remains the default to reduce `vendor_dlkm` KMI risk.
Choosing another tick rate is an explicit compatibility tradeoff. The local
`patches/tick-rate-500.patch` adds the missing 500 Hz option to the kernel
timer-frequency Kconfig choice. Kernel branding is restricted to the
AnyKernel3 banner/installer and ZIP filename:
the build does not append `-Sukuna` or `-dirty` to `UTS_RELEASE`. FinaSU v2.3.0
builds retain its expected size/hash/preinit make flags. The `CONFIG_HEADERS_INSTALL`
entry is requested by FinaSU's fragment, although standard Linux Kconfig does
not define it (kernel header installation is a Make target).

## Repository layout

```text
.github/workflows/build.yml   workflow matrix, build, diagnostics, release
addons/                       optional patchers and focused Kconfig fragments
configs/                      shared X6870 and feature configuration fragments
patches/.gitkeep              reviewed local patch overrides
root_managers/                isolated setup and config per root manager
scripts/                      setup, config, packaging, diagnostics, runner prep
susfs/                        isolated SUSFS patcher and Kconfig fragment
```
