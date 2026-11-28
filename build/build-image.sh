#!/bin/bash
# Build the root file system with mmdebstrap and assemble the images:
#   out/utone-linux.img    disk image: EFI partition, read-only root, utone-data
#   out/utone-linux.iso    hybrid ISO (DVD or USB), settings kept in RAM
set -euo pipefail
cd "$(dirname "$0")/.."
TOP=$PWD
OUT=$TOP/out
CACHE=$TOP/cache
NAME=${IMAGE_NAME:-utone-linux}
SUITE=${SUITE:-trixie}
ROOT=$OUT/rootfs
DATA_MIB=${DATA_MIB:-1024}
W=$OUT/work
mkdir -p "$CACHE/apt" "$W"

echo "==> root file system"
rm -rf "$ROOT"
packages=$(sed 's/#.*//' build/packages.list | xargs | tr ' ' ',')
mmdebstrap --mode=root --variant=minbase \
    --components="main contrib non-free non-free-firmware" \
    --aptopt='APT::Install-Recommends "false"' \
    --dpkgopt='path-exclude=/usr/share/man/*' \
    --dpkgopt='path-exclude=/usr/share/info/*' \
    --dpkgopt='path-exclude=/usr/share/doc/*' \
    --dpkgopt='path-include=/usr/share/doc/*/copyright' \
    --dpkgopt='path-exclude=/usr/share/locale/*' \
    --dpkgopt='path-include=/usr/share/locale/locale.alias' \
    --include="$packages" \
    --skip=download/empty --skip=essential/unlink \
    --setup-hook='mkdir -p "$1"/var/cache/apt/archives' \
    --setup-hook="sync-in $CACHE/apt /var/cache/apt/archives" \
    --essential-hook="sync-in $TOP/initramfs /" \
    --customize-hook="sync-out /var/cache/apt/archives $CACHE/apt" \
    --customize-hook="$TOP/build/customize.sh \"\$1\"" \
    "$SUITE" "$ROOT" http://deb.debian.org/debian

KERNEL=$(ls "$ROOT"/boot/vmlinuz-* | sort -V | tail -1)
INITRD=$(ls "$ROOT"/boot/initrd.img-* | sort -V | tail -1)
SDBOOT=/usr/lib/systemd/boot/efi/systemd-bootx64.efi
CMDLINE="ro init=/usr/sbin/utone-init quiet"

# FAT image with systemd-boot, the kernel and the initramfs. $1: image, $2: options
make_esp() {
    local img=$1 options=$2 mib
    mib=$(( ( $(stat -c %s "$KERNEL") + $(stat -c %s "$INITRD") ) / 1048576 + 32 ))
    rm -f "$img"
    mkfs.vfat -C -n UTONE-EFI "$img" $((mib * 1024)) >/dev/null
    mmd -i "$img" ::/EFI ::/EFI/BOOT ::/loader ::/loader/entries
    mcopy -i "$img" "$SDBOOT" ::/EFI/BOOT/BOOTX64.EFI
    mcopy -i "$img" "$KERNEL" ::/vmlinuz
    mcopy -i "$img" "$INITRD" ::/initrd.img
    # timeout 0: boot at once; hold a key (e.g. space) at power on for the menu
    printf 'default utone.conf\ntimeout 0\neditor no\n' | mcopy -i "$img" - ::/loader/loader.conf
    printf 'title utone-linux\nlinux /vmlinuz\ninitrd /initrd.img\noptions %s\n' "$options" |
        mcopy -i "$img" - ::/loader/entries/utone.conf
}

echo "==> disk image"
ROOT_UUID=$(uuidgen)
make_esp "$W/esp.img" "root=PARTUUID=$ROOT_UUID $CMDLINE"
# The root file system is mounted read-only: make it just big enough. Start
# from the size of the tree plus a little, and grow by 10% until it fits.
rm -f "$W/root.img" "$W/data.img"
root_mib=$(( $(du -sm "$ROOT" | cut -f1) * 105 / 100 + 64 ))
until mke2fs -q -t ext4 -L utone-root -O ^has_journal -m 0 -N $(( $(find "$ROOT" | wc -l) + 4096 )) \
        -d "$ROOT" "$W/root.img" "${root_mib}M" 2>/dev/null; do
    rm -f "$W/root.img"
    root_mib=$(( root_mib * 11 / 10 ))
done
mke2fs -q -t ext4 -L utone-data "$W/data.img" "${DATA_MIB}M"

esp_s=$(( $(stat -c %s "$W/esp.img") / 512 ))
root_s=$(( root_mib * 2048 ))
data_s=$(( DATA_MIB * 2048 ))
img=$OUT/$NAME.img
rm -f "$img"
truncate -s $(( (2048 + esp_s + root_s + data_s + 2048) * 512 )) "$img"
sfdisk -q "$img" <<SFDISK
label: gpt
start=2048, size=$esp_s, type=uefi, name=esp
size=$root_s, type=4f68bce3-e8cd-4db1-96e7-fbcaf984b709, uuid=$ROOT_UUID, name=root
size=$data_s, type=linux, name=utone-data
SFDISK
dd if="$W/esp.img" of="$img" bs=512 seek=2048 conv=notrunc,sparse status=none
dd if="$W/root.img" of="$img" bs=512 seek=$((2048 + esp_s)) conv=notrunc,sparse status=none
dd if="$W/data.img" of="$img" bs=512 seek=$((2048 + esp_s + root_s)) conv=notrunc,sparse status=none
bmaptool -q create -o "$img.bmap" "$img"

echo "==> ISO"
iso=$W/iso
rm -rf "$iso" && mkdir -p "$iso/live" "$iso/boot"
mksquashfs "$ROOT" "$iso/live/root.squashfs" -comp zstd -Xcompression-level 3 -noappend -quiet
make_esp "$iso/boot/efiboot.img" "boot=utone $CMDLINE"
rm -f "$OUT/$NAME.iso"
xorriso -as mkisofs -quiet -o "$OUT/$NAME.iso" -V UTONE -R -J \
    -e boot/efiboot.img -no-emul-boot -isohybrid-gpt-basdat "$iso"

rm -rf "$W"
ls -l "$OUT/$NAME".*
