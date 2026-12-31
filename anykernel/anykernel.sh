### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers

### AnyKernel setup
# Flash karte waqt screen par dikhne wali details
properties() { '
kernel.string=Sukuna Kernel (6.1 LTS) by sukunakai
do.devicecheck=0
do.modules=0
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
do.check_boot_version=0
device.name1=
device.name2=
device.name3=
device.name4=
device.name5=
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties

### AnyKernel install
block=boot
is_slot_device=auto
ramdisk_compression=auto
patch_vbmeta_flag=auto
no_magisk_check=1

# AnyKernel3 ke core helper functions load karna
. tools/ak3-core.sh

# GKI kernel version check (sirf safety ke liye)
kernel_version=$(cat /proc/version | awk -F '-' '{print $1}' | awk '{print $3}')
case $kernel_version in
    5.1*) ksu_supported=true ;;
    6.1*) ksu_supported=true ;;
    6.6*) ksu_supported=true ;;
    *) ksu_supported=false ;;
esac

ui_print " " "  -> Sukuna GKI Supported: $ksu_supported"
$ksu_supported || abort "  -> Non-GKI device, abort."

# Boot image ko split karke kernel image dalna aur wapas flash karna
split_boot

if [ -f "$SPLITIMG/ramdisk.cpio" ]; then
    unpack_ramdisk
    write_boot
else
    flash_boot
fi

ui_print " "
ui_print "Sukuna Kernel flashed successfully!"
ui_print " "
