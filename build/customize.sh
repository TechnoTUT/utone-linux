#!/bin/bash
# mmdebstrap customize hook: turns the bootstrapped tree ($1) into utone-linux.
set -euo pipefail
ROOT=$1
TOP=$(cd "$(dirname "$0")/.." && pwd)
in_root() { chroot "$ROOT" "$@"; }

# Files of this repository and the applications built by build-apps.sh, owned
# by root. Not "chown -R" afterwards: it would clear the setuid bits and the
# groups of the packaged files (sudo, /etc/shadow, ...).
cp -a --no-preserve=ownership "$TOP/rootfs/." "$ROOT/"
for d in "$TOP"/out/apps/*/; do cp -a --no-preserve=ownership "$d." "$ROOT/"; done
chmod 440 "$ROOT/etc/sudoers.d/utone"
in_root ldconfig

# One login user without a password; the services run as this user too.
in_root useradd -m -s /bin/bash -G sudo,video,input,render,audio,dialout utone
in_root passwd -d utone >/dev/null

in_root systemctl enable utone-hostname.service
# Nothing to update on a read-only root file system
in_root systemctl mask apt-daily.timer apt-daily-upgrade.timer dpkg-db-backup.timer e2scrub_all.timer 2>/dev/null || true

# Settings that must differ per machine or are made on the first boot
echo localhost > "$ROOT/etc/hostname"
printf '127.0.0.1\tlocalhost\n::1\t\tlocalhost ip6-localhost ip6-loopback\n' > "$ROOT/etc/hosts"
# "uninitialized": systemd treats the boot as the first one and writes the ID
echo uninitialized > "$ROOT/etc/machine-id"
rm -f "$ROOT/var/lib/dbus/machine-id" "$ROOT"/etc/ssh/ssh_host_*
echo 'LANG=C.UTF-8' > "$ROOT/etc/default/locale"
mkdir -p "$ROOT/data" "$ROOT/boot/efi"

# Not needed at run time
rm -rf "$ROOT"/var/lib/apt/lists/* "$ROOT"/var/cache/apt/*.bin "$ROOT"/var/log/*.log \
       "$ROOT"/var/cache/debconf/*-old "$ROOT"/var/lib/dpkg/*-old
