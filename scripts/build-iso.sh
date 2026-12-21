#!/usr/bin/env bash
###############################################################################
# Tejasvi OS - Automated Live-Build ISO Generator
# Production-grade CI/CD build script for Debian Bookworm-based ISO
###############################################################################
set -euo pipefail

# =============================================================================
# Configuration
# =============================================================================
DISTRO="bookworm"
ARCH="amd64"
BUILD_DIR="build"
LOG_FILE="/tmp/tejasvi-build.log"

# =============================================================================
# Logging helpers
# =============================================================================
log()  { echo "[+] $*" | tee -a "$LOG_FILE"; }
err()  { echo "[-] ERROR: $*" | tee -a "$LOG_FILE" >&2; }
die()  { err "$*"; exit 1; }

# =============================================================================
# Pre-flight checks
# =============================================================================
log "Initializing Tejasvi OS ISO Build Pipeline..."

if [ "${EUID:-$(id -u)}" -ne 0 ]; then
  die "This script must be run as root (sudo)."
fi

log "Ensuring live-build and build dependencies are installed..."

if ! command -v lb &>/dev/null; then
  log "live-build not found, installing build dependencies..."
  apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    live-build \
    debootstrap \
    xorriso \
    squashfs-tools \
    genisoimage \
    dpkg-dev \
    fakeroot \
    debhelper \
    isolinux \
    syslinux \
    grub-pc-bin \
    grub-efi-amd64-bin \
    mtools \
    linux-image-amd64 \
    dos2unix \
    || die "Failed to install build dependencies"
fi

# Verify live-build version
LB_VERSION=$(lb --version 2>/dev/null || echo "unknown")
log "live-build version: $LB_VERSION"

# =============================================================================
# Clean and prepare build directory
# =============================================================================
log "Preparing build directory..."
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"
cd "$BUILD_DIR" || die "Cannot cd to $BUILD_DIR"

# Clean any previous live-build state
lb clean --purge 2>/dev/null || true

# =============================================================================
# Fix CRLF line endings (Windows-safe)
# =============================================================================
log "Converting config files to Unix line endings..."
find ../config -type f \( -name "*.conf" -o -name "*.list" -o -name "*.service" \) \
  -exec dos2unix -q {} \; 2>/dev/null || true

# =============================================================================
# Configure live-build
# =============================================================================
log "Configuring live-build for Debian $DISTRO ($ARCH)..."

lb config \
  --mode debian \
  --distribution "$DISTRO" \
  --architectures "$ARCH" \
  --linux-flavours "$ARCH" \
  --linux-packages "linux-image-amd64" \
  --binary-images iso-hybrid \
  --debian-installer false \
  --archive-areas "main contrib non-free non-free-firmware" \
  --mirror-bootstrap "http://deb.debian.org/debian/" \
  --mirror-chroot "http://deb.debian.org/debian/" \
  --mirror-chroot-security "http://security.debian.org/debian-security" \
  --mirror-binary "http://deb.debian.org/debian/" \
  --mirror-binary-security "http://security.debian.org/debian-security" \
  --bootappend-live "boot=live components quiet splash" \
  --initramfs compression lz4 \
  --firmware-binary non-free \
  --backports true \
  --debug \
  || die "lb config failed"

log "live-build configuration complete."

# =============================================================================
# Inject package lists
# =============================================================================
log "Injecting package lists..."
mkdir -p config/package-lists

# Validate that package list files exist
for pkg_file in \
  ../config/packages/base.list \
  ../config/packages/desktop.list \
  ../config/packages/compat-windows.list \
  ../config/packages/server.list; do
  if [ ! -f "$pkg_file" ]; then
    log "WARNING: $pkg_file not found, skipping..."
    continue
  fi
  log "Including package list: $pkg_file"
done

cat ../config/packages/base.list \
    ../config/packages/desktop.list \
    ../config/packages/compat-windows.list \
    ../config/packages/server.list \
    > config/package-lists/tejasvi.list.chroot \
    || die "Failed to create package list"

log "Package list injected successfully."

# =============================================================================
# Inject hooks and configs into chroot
# =============================================================================
log "Injecting system configuration files..."

# Kernel hardening
mkdir -p config/includes.chroot/etc/sysctl.d
cp ../config/kernel/hardening.sysctl.conf config/includes.chroot/etc/sysctl.d/99-hardening.conf \
  || log "WARNING: Failed to copy hardening.sysctl.conf"

# Firewall (nftables) - now includes shebang
mkdir -p config/includes.chroot/etc
cp ../config/firewall/nftables.conf config/includes.chroot/etc/nftables.conf \
  || log "WARNING: Failed to copy nftables.conf"

# tejasvi-ctl CLI tool
mkdir -p config/includes.chroot/usr/local/bin
cp ../scripts/tejasvi-ctl config/includes.chroot/usr/local/bin/tejasvi-ctl
chmod +x config/includes.chroot/usr/local/bin/tejasvi-ctl

# VM detection service (fixed: no circular dependency)
mkdir -p config/includes.chroot/etc/systemd/system
cp ../config/vm/vm-detect.service config/includes.chroot/etc/systemd/system/vm-detect.service

mkdir -p config/includes.chroot/etc/systemd/system/multi-user.target.wants
ln -sf /etc/systemd/system/vm-detect.service \
  config/includes.chroot/etc/systemd/system/multi-user.target.wants/vm-detect.service

log "Configuration files injected successfully."

# =============================================================================
# Build ISO
# =============================================================================
log "Building ISO with live-build (this may take 10-20 minutes)..."
lb build 2>&1 | tee "$LOG_FILE" || die "lb build failed"

# Verify ISO was created
ISO_FILE=$(find . -name "*.iso" -type f 2>/dev/null | head -n 1 || true)
if [ -z "$ISO_FILE" ]; then
  die "Build completed but no ISO file found!"
fi

log "Build complete! ISO generated: $ISO_FILE"
ls -lh "$ISO_FILE"
