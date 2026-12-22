#!/usr/bin/env bash
# Tejasvi OS - Minimal Live-Build ISO Generator
# Simplified for CI compatibility - only essential flags
set -euo pipefail

DISTRO="bookworm"
ARCH="amd64"
BUILD_DIR="build"
LOG_FILE="/tmp/tejasvi-build.log"

log()  { echo "[+] $*" | tee -a "$LOG_FILE"; }
err()  { echo "[-] ERROR: $*" | tee -a "$LOG_FILE" >&2; }
die()  { err "$*"; exit 1; }

if [ "${EUID:-$(id -u)}" -ne 0 ]; then die "This script must be run as root (sudo)."; fi

log "Ensuring live-build and dependencies are installed..."

if ! command -v lb &>/dev/null; then
  log "Installing live-build..."
  apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    live-build debootstrap xorriso squashfs-tools \
    genisoimage dpkg-dev fakeroot debhelper \
    isolinux syslinux grub-pc-bin grub-efi-amd64-bin mtools \
    linux-image-amd64 dos2unix \
    || die "Failed to install build dependencies"
fi

log "Preparing build directory..."
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"
cd "$BUILD_DIR" || die "Cannot cd to $BUILD_DIR"

lb clean --purge 2>/dev/null || true

log "Converting config files..."
find ../config -type f \( -name "*.conf" -o -name "*.list" -o -name "*.service" \) \
  -exec dos2unix -q {} \; 2>/dev/null || true

log "Configuring live-build..."
lb config \
  --distribution "$DISTRO" \
  --architectures "$ARCH" \
  --binary-images iso-hybrid \
  --debian-installer false \
  --archive-areas "main contrib non-free non-free-firmware" \
  --mirror-bootstrap "http://deb.debian.org/debian/" \
  --mirror-chroot "http://deb.debian.org/debian/" \
  --mirror-chroot-security "http://security.debian.org/debian-security" \
  --mirror-binary "http://deb.debian.org/debian/" \
  --mirror-binary-security "http://security.debian.org/debian-security" \
  || die "lb config failed"

log "Injecting package lists..."
mkdir -p config/package-lists
for pkg_file in \
  ../config/packages/base.list \
  ../config/packages/desktop.list \
  ../config/packages/compat-windows.list \
  ../config/packages/server.list; do
  [ -f "$pkg_file" ] || log "WARNING: $pkg_file not found"
done

cat ../config/packages/base.list \
    ../config/packages/desktop.list \
    ../config/packages/compat-windows.list \
    ../config/packages/server.list \
    > config/package-lists/tejasvi.list.chroot \
    || die "Failed to create package list"

log "Injecting configs..."
mkdir -p config/includes.chroot/etc/sysctl.d
cp ../config/kernel/hardening.sysctl.conf config/includes.chroot/etc/sysctl.d/99-hardening.conf \
  || log "WARNING: hardening.sysctl.conf skip"

mkdir -p config/includes.chroot/etc
cp ../config/firewall/nftables.conf config/includes.chroot/etc/nftables.conf \
  || log "WARNING: nftables.conf skip"

mkdir -p config/includes.chroot/usr/local/bin
cp ../scripts/tejasvi-ctl config/includes.chroot/usr/local/bin/tejasvi-ctl
chmod +x config/includes.chroot/usr/local/bin/tejasvi-ctl

mkdir -p config/includes.chroot/etc/systemd/system
cp ../config/vm/vm-detect.service config/includes.chroot/etc/systemd/system/vm-detect.service

log "Building ISO..."
lb build 2>&1 | tee "$LOG_FILE" || die "lb build failed"

ISO_FILE=$(find . -name "*.iso" -type f 2>/dev/null | head -n 1 || true)
[ -z "$ISO_FILE" ] && die "No ISO found!"

log "Build complete! ISO: $ISO_FILE"
