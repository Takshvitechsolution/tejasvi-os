#!/usr/bin/env bash
set -euo pipefail

echo "[+] Initializing Tejasvi OS ISO Build Pipeline..."

# Check root privileges
if [ "${EUID:-$(id -u)}" -ne 0 ]; then
  echo "[-] Error: This script must be run as root (sudo)." >&2
  exit 1
fi

# Ensure live-build is installed
if ! command -v lb &>/dev/null; then
  echo "[*] Installing live-build..."
  apt-get update && apt-get install -y live-build debootstrap xorriso squashfs-tools
fi

BUILD_DIR="build"
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"
cd "$BUILD_DIR"

# Configure live-build
lb config \
  --distribution bookworm \
  --architectures amd64 \
  --binary-images iso \
  --debian-installer false \
  --archive-areas "main contrib non-free-firmware"

# Inject package lists
mkdir -p config/package-lists
cat ../config/packages/base.list ../config/packages/desktop.list ../config/packages/compat-windows.list ../config/packages/server.list > config/package-lists/tejasvi.list.chroot

# Inject hooks and configs
mkdir -p config/includes.chroot/etc/sysctl.d
cp ../config/kernel/hardening.sysctl.conf config/includes.chroot/etc/sysctl.d/99-hardening.conf

mkdir -p config/includes.chroot/etc/nftables.conf
cp ../config/firewall/nftables.conf config/includes.chroot/etc/nftables.conf

mkdir -p config/includes.chroot/usr/local/bin
cp ../scripts/tejasvi-ctl config/includes.chroot/usr/local/bin/tejasvi-ctl
chmod +x config/includes.chroot/usr/local/bin/tejasvi-ctl

mkdir -p config/includes.chroot/etc/systemd/system
cp ../config/vm/vm-detect.service config/includes.chroot/etc/systemd/system/vm-detect.service

mkdir -p config/includes.chroot/etc/systemd/system/multi-user.target.wants
ln -sf /etc/systemd/system/vm-detect.service config/includes.chroot/etc/systemd/system/multi-user.target.wants/vm-detect.service

# Build ISO
echo "[*] Building ISO with live-build..."
lb build

echo "[+] Build complete! ISO generated successfully."
