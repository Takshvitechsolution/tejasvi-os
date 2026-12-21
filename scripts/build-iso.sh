#!/usr/bin/env bash
set -euo pipefail

echo "[+] Initializing Tejasvi OS ISO Build Pipeline..."
set -x

# Check root privileges
if [ "${EUID:-$(id -u)}" -ne 0 ]; then
  echo "[-] Error: This script must be run as root (sudo)." >&2
  exit 1
fi

# Ensure live-build and dependencies are installed
if ! command -v lb &>/dev/null; then
  echo "[*] Installing live-build and dependencies..."
  apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    live-build debootstrap xorriso squashfs-tools \
    genisoimage dpkg-dev fakeroot debhelper \
    isolinux syslinux grub-pc-bin grub-efi-amd64-bin mtools \
    linux-image-amd64
fi

BUILD_DIR="build"
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"
cd "$BUILD_DIR"

# Configure live-build for Debian Bookworm
echo "[*] Configuring live-build..."
lb config \
  --distribution bookworm \
  --architectures amd64 \
  --linux-flavours amd64 \
  --linux-packages linux-image-amd64 \
  --binary-images iso-hybrid \
  --archive-areas "main contrib non-free-firmware" \
  --mirror-bootstrap "http://deb.debian.org/debian/" \
  --mirror-chroot "http://deb.debian.org/debian/" \
  --mirror-chroot-security "http://security.debian.org/debian-security" \
  --mirror-binary "http://deb.debian.org/debian/" \
  --mirror-binary-security "http://security.debian.org/debian-security" \
  --bootappend-live "boot=live components quiet splash" \
  --initramfs compression lz4 \
  --firmware-binary non-free

# Inject package lists
mkdir -p config/package-lists
cat ../config/packages/base.list \
    ../config/packages/desktop.list \
    ../config/packages/compat-windows.list \
    ../config/packages/server.list \
    > config/package-lists/tejasvi.list.chroot

# Inject hooks and configs
mkdir -p config/includes.chroot/etc/sysctl.d
cp ../config/kernel/hardening.sysctl.conf config/includes.chroot/etc/sysctl.d/99-hardening.conf

mkdir -p config/includes.chroot/etc
cp ../config/firewall/nftables.conf config/includes.chroot/etc/nftables.conf

mkdir -p config/includes.chroot/usr/local/bin
cp ../scripts/tejasvi-ctl config/includes.chroot/usr/local/bin/tejasvi-ctl
chmod +x config/includes.chroot/usr/local/bin/tejasvi-ctl

mkdir -p config/includes.chroot/etc/systemd/system
cp ../config/vm/vm-detect.service config/includes.chroot/etc/systemd/system/vm-detect.service

mkdir -p config/includes.chroot/etc/systemd/system/multi-user.target.wants
ln -sf /etc/systemd/system/vm-detect.service config/includes.chroot/etc/systemd/system/multi-user.target.wants/vm-detect.service

# Build ISO
echo "[*] Building ISO with live-build (this may take 10-20 minutes)..."
lb build

echo "[+] Build complete! ISO generated successfully."
