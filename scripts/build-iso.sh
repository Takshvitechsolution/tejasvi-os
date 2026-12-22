#!/usr/bin/env bash
###############################################################################
# Tejasvi OS - Automated Live-Build ISO Generator
# Targets Debian 12 (Bookworm) amd64 hybrid ISO (BIOS + UEFI)
###############################################################################
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
DISTRO="${TEJASVI_DISTRO:-bookworm}"
ARCH="${TEJASVI_ARCH:-amd64}"
BUILD_DIR="${REPO_ROOT}/build"
LOG_FILE="${BUILD_DIR}/build.log"

log() { echo "[+] $*"; }
err() { echo "[-] ERROR: $*" >&2; }
die() { err "$*"; exit 1; }

if [ "${EUID:-$(id -u)}" -ne 0 ]; then
  die "This script must be run as root (sudo)."
fi

# Ensure live-build toolchain is installed (Debian host/container package list)
if ! command -v lb &>/dev/null; then
  log "Installing live-build toolchain..."
  apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    live-build \
    debootstrap \
    debian-archive-keyring \
    xorriso \
    squashfs-tools \
    genisoimage \
    isolinux \
    syslinux \
    syslinux-common \
    grub-pc-bin \
    grub-efi-amd64-bin \
    dosfstools \
    mtools \
    rsync \
    dos2unix \
    cpio \
    kmod \
    ca-certificates \
    curl
fi

log "Preparing clean build directory at ${BUILD_DIR}..."
rm -rf "${BUILD_DIR}"
mkdir -p "${BUILD_DIR}"
cd "${BUILD_DIR}"

# Normalize line endings on staged configs inside build directory only
stage_unix_file() {
  local src="$1"
  local dst="$2"
  mkdir -p "$(dirname "${dst}")"
  tr -d '\r' < "${src}" > "${dst}"
}

log "Configuring live-build for Debian ${DISTRO} (${ARCH})..."
lb config \
  --mode debian \
  --distribution "${DISTRO}" \
  --architectures "${ARCH}" \
  --linux-flavours "${ARCH}" \
  --binary-images iso-hybrid \
  --debian-installer false \
  --archive-areas "main contrib non-free non-free-firmware" \
  --mirror-bootstrap "http://deb.debian.org/debian/" \
  --mirror-chroot "http://deb.debian.org/debian/" \
  --mirror-chroot-security "http://security.debian.org/debian-security" \
  --mirror-binary "http://deb.debian.org/debian/" \
  --mirror-binary-security "http://security.debian.org/debian-security" \
  --bootappend-live "boot=live components quiet splash"

log "Injecting base + desktop package lists..."
mkdir -p config/package-lists
{
  tr -d '\r' < "${REPO_ROOT}/config/packages/base.list"
  echo ""
  tr -d '\r' < "${REPO_ROOT}/config/packages/desktop.list"
} > config/package-lists/tejasvi.list.chroot

log "Staging modular package lists in /etc/tejasvi/..."
for list_file in "${REPO_ROOT}"/config/packages/*.list; do
  [ -f "${list_file}" ] || continue
  stage_unix_file "${list_file}" "config/includes.chroot/etc/tejasvi/$(basename "${list_file}")"
done

log "Injecting hardening, firewall, CLI tools, and VM auto-detection unit..."
stage_unix_file "${REPO_ROOT}/config/kernel/hardening.sysctl.conf" \
  "config/includes.chroot/etc/sysctl.d/99-hardening.conf"

stage_unix_file "${REPO_ROOT}/config/firewall/nftables.conf" \
  "config/includes.chroot/etc/nftables.conf"

stage_unix_file "${REPO_ROOT}/scripts/tejasvi-ctl" \
  "config/includes.chroot/usr/local/bin/tejasvi-ctl"
chmod 0755 "config/includes.chroot/usr/local/bin/tejasvi-ctl"

stage_unix_file "${REPO_ROOT}/scripts/setup-compat.sh" \
  "config/includes.chroot/usr/local/bin/setup-compat.sh"
chmod 0755 "config/includes.chroot/usr/local/bin/setup-compat.sh"

stage_unix_file "${REPO_ROOT}/config/vm/vm-detect.service" \
  "config/includes.chroot/etc/systemd/system/vm-detect.service"
mkdir -p "config/includes.chroot/etc/systemd/system/multi-user.target.wants"
ln -sf /etc/systemd/system/vm-detect.service \
  "config/includes.chroot/etc/systemd/system/multi-user.target.wants/vm-detect.service"

log "Building Tejasvi OS ISO (logging to ${LOG_FILE})..."
lb build 2>&1 | tee "${LOG_FILE}"

ISO_FILE="$(find "${BUILD_DIR}" -maxdepth 1 -name '*.iso' -type f | head -n 1 || true)"
if [ -z "${ISO_FILE}" ]; then
  die "lb build finished, but no .iso image was found in ${BUILD_DIR}"
fi

log "Build complete: ${ISO_FILE}"
ls -lh "${ISO_FILE}"
