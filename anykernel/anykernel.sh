### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers

### AnyKernel setup
properties() { '
kernel.string=Sukuna Kernel (6.1 LTS) by sukunakai
do.devicecheck=0
do.modules=0
do.systemless=1
do.cleanup=1
do.cleanuponabort=0
device.name1=X6870
device.name2=Infinix-X6870
supported.versions=14-16
'; }

### AnyKernel install
block=boot;
is_slot_device=1;
ramdisk_compression=auto;
patch_vbmeta_flag=auto;

# Import functions/variables and setup patching
. tools/ak3-core.sh;

# Dump & write kernel Image into boot.img
dump_boot;
write_boot;
