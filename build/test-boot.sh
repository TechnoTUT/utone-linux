#!/bin/bash
# Boot out/<name>.img and out/<name>.iso in QEMU (UEFI) and check that each
# reaches the login prompt with a hostname derived from the MAC address (QEMU's
# NIC: 52:54:00:12:34:56, so utone-123456) and that no unit failed. Prints the
# time to the prompt. $1: img, iso or all (default).
set -euo pipefail
cd "$(dirname "$0")/.."
NAME=${IMAGE_NAME:-utone-linux}
T=out/test
rm -rf "$T" && mkdir -p "$T"

accel=(-accel tcg)
[ -w /dev/kvm ] && accel=(-accel kvm -cpu host)

# Show the console on the serial port too (the images only use the screen).
# $1: FAT image, $2: offset ("@@1M" for the ESP of the disk image)
serial_console() {
    mcopy -o -i "$1$2" ::/loader/entries/utone.conf "$T/entry.conf"
    sed -i 's/ quiet/ console=ttyS0,115200 quiet/' "$T/entry.conf"
    mcopy -o -i "$1$2" "$T/entry.conf" ::/loader/entries/utone.conf
}

# $1: label, $@: QEMU options for the boot medium
boot() {
    local label=$1 log=$T/$1.log ok= qemu start elapsed
    shift
    cp /usr/share/OVMF/OVMF_VARS_4M.fd "$T/vars.fd"
    start=$(date +%s%N)
    qemu-system-x86_64 "${accel[@]}" -machine q35 -m 2048 -smp 2 -display none \
        -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
        -drive if=pflash,format=raw,file="$T/vars.fd" "$@" \
        -netdev user,id=n0 -device virtio-net-pci,netdev=n0,mac=52:54:00:12:34:56 \
        -serial file:"$log" -monitor none &
    qemu=$!
    for _ in $(seq 1800); do
        if grep -a -q -E 'utone-123456 login:' "$log" 2>/dev/null; then ok=1; break; fi
        kill -0 $qemu 2>/dev/null || break
        sleep 0.1
    done
    elapsed=$(( ($(date +%s%N) - start) / 1000000 ))
    # give failing units a moment to be reported
    [ -n "$ok" ] && sleep 3
    kill $qemu 2>/dev/null || true
    wait $qemu 2>/dev/null || true
    if [ -z "$ok" ]; then
        echo "FAIL ($label): no login prompt with the hostname utone-123456"
        tail -n 40 "$log"
        return 1
    fi
    if grep -a -q 'FAILED' "$log"; then
        echo "FAIL ($label): some units failed"
        grep -a 'FAILED' "$log"
        return 1
    fi
    echo "OK ($label): login prompt after $((elapsed / 1000)).$((elapsed % 1000 / 100)) s (including the UEFI firmware)"
}

test_img() {
    cp --sparse=always "out/$NAME.img" "$T/disk.img"
    serial_console "$T/disk.img" @@1M
    boot img -drive file="$T/disk.img",if=virtio,format=raw
}

test_iso() {
    xorriso -osirrox on -indev "out/$NAME.iso" -extract /boot/efiboot.img "$T/efiboot.img" 2>/dev/null
    chmod u+w "$T/efiboot.img"
    serial_console "$T/efiboot.img" ""
    xorriso -indev "out/$NAME.iso" -outdev "$T/test.iso" -boot_image any replay \
        -map "$T/efiboot.img" /boot/efiboot.img 2>/dev/null
    boot iso -drive file="$T/test.iso",if=none,id=cd,media=cdrom,readonly=on -device ide-cd,drive=cd
}

case ${1:-all} in
img) test_img ;;
iso) test_iso ;;
all) test_img; test_iso ;;
*) echo "usage: $0 [img|iso|all]"; exit 2 ;;
esac
