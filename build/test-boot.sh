#!/bin/bash
# Boot out/<name>.img in QEMU (UEFI) and check that it reaches the login prompt
# with a hostname derived from the MAC address (QEMU's NIC: 52:54:00:12:34:56,
# so utone-123456) and that no unit failed. Prints the time to the prompt.
set -euo pipefail
cd "$(dirname "$0")/.."
NAME=${IMAGE_NAME:-utone-linux}
T=out/test
rm -rf "$T" && mkdir -p "$T"
cp --sparse=always "out/$NAME.img" "$T/disk.img"
cp /usr/share/OVMF/OVMF_VARS_4M.fd "$T/vars.fd"

# Show the console on the serial port (the image itself only uses the screen)
mcopy -o -i "$T/disk.img@@1M" ::/loader/entries/utone.conf "$T/entry.conf"
sed -i 's/ quiet/ console=ttyS0,115200 quiet/' "$T/entry.conf"
mcopy -o -i "$T/disk.img@@1M" "$T/entry.conf" ::/loader/entries/utone.conf

accel=(-accel tcg)
[ -w /dev/kvm ] && accel=(-accel kvm -cpu host)
start=$(date +%s%N)
qemu-system-x86_64 "${accel[@]}" -machine q35 -m 2048 -smp 2 -display none \
    -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
    -drive if=pflash,format=raw,file="$T/vars.fd" \
    -drive file="$T/disk.img",if=virtio,format=raw \
    -netdev user,id=n0 -device virtio-net-pci,netdev=n0,mac=52:54:00:12:34:56 \
    -serial file:"$T/serial.log" -monitor none &
qemu=$!
trap 'kill $qemu 2>/dev/null || true' EXIT

ok=
for _ in $(seq 1800); do
    if grep -a -q -E 'utone-123456 login:' "$T/serial.log" 2>/dev/null; then ok=1; break; fi
    kill -0 $qemu 2>/dev/null || break
    sleep 0.1
done
elapsed=$(( ($(date +%s%N) - start) / 1000000 ))
# give failing units a moment to be reported
sleep 3
if [ -z "$ok" ]; then
    echo "FAIL: no login prompt with the hostname utone-123456"
    tail -n 40 "$T/serial.log"
    exit 1
fi
if grep -a -q 'FAILED' "$T/serial.log"; then
    echo "FAIL: some units failed"
    grep -a 'FAILED' "$T/serial.log"
    exit 1
fi
echo "OK: login prompt after $((elapsed / 1000)).$((elapsed % 1000 / 100)) s (including the UEFI firmware)"
