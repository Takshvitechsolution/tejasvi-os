#!/usr/bin/env bash
###############################################################################
# Tejasvi OS - Automated Live-Build ISO Generator
# Targets Debian 12 (Bookworm) base -> fully branded Tejasvi OS 1.0 hybrid ISO
###############################################################################
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
DISTRO="${TEJASVI_DISTRO:-bookworm}"
ARCH="${TEJASVI_ARCH:-amd64}"
BUILD_DIR="${REPO_ROOT}/build"
LOG_FILE="${BUILD_DIR}/build.log"
BRAND_DIR="${REPO_ROOT}/config/branding"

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

# Normalize line endings on staged text configs inside build directory only
stage_unix_file() {
  local src="$1"
  local dst="$2"
  mkdir -p "$(dirname "${dst}")"
  tr -d '\r' < "${src}" > "${dst}"
}

copy_binary_file() {
  local src="$1"
  local dst="$2"
  mkdir -p "$(dirname "${dst}")"
  cp -f "${src}" "${dst}"
}

log "Configuring live-build for Tejasvi OS 1.0 (${DISTRO}/${ARCH})..."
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
  --iso-application "Tejasvi OS" \
  --iso-publisher "Tejasvi OS" \
  --iso-volume "TEJASVI_OS" \
  --bootappend-live "boot=live components quiet splash hostname=tejasvi-os username=user user-fullname=Tejasvi"

log "Injecting base + full GUI desktop package lists..."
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

log "Injecting Tejasvi OS branding, logo, Plymouth theme, LightDM & LXQt config..."
# OS identity files
stage_unix_file "${BRAND_DIR}/os-release" "config/includes.chroot/etc/os-release"
stage_unix_file "${BRAND_DIR}/lsb-release" "config/includes.chroot/etc/lsb-release"
printf "Tejasvi OS 1.0 \\n \\l\n\n" > "config/includes.chroot/etc/issue"
printf "Tejasvi OS 1.0\n" > "config/includes.chroot/etc/issue.net"
printf "tejasvi-os\n" > "config/includes.chroot/etc/hostname"
printf "Welcome to Tejasvi OS 1.0 — Versatile, Secure, Fast.\nRun 'tejasvi-ctl status' for system info.\n" > "config/includes.chroot/etc/motd"

# Wallpaper & icons
copy_binary_file "${BRAND_DIR}/wallpaper.png" "config/includes.chroot/usr/share/backgrounds/tejasvi/wallpaper.png"
copy_binary_file "${BRAND_DIR}/tejasvi-icon.png" "config/includes.chroot/usr/share/pixmaps/tejasvi-icon.png"
copy_binary_file "${BRAND_DIR}/tejasvi-logo-512.png" "config/includes.chroot/usr/share/pixmaps/tejasvi-logo.png"

# Plymouth custom boot splash theme
stage_unix_file "${BRAND_DIR}/plymouth/tejasvi.plymouth" "config/includes.chroot/usr/share/plymouth/themes/tejasvi/tejasvi.plymouth"
stage_unix_file "${BRAND_DIR}/plymouth/tejasvi.script" "config/includes.chroot/usr/share/plymouth/themes/tejasvi/tejasvi.script"
copy_binary_file "${BRAND_DIR}/plymouth-logo.png" "config/includes.chroot/usr/share/plymouth/themes/tejasvi/logo.png"
copy_binary_file "${BRAND_DIR}/plymouth/progress_box.png" "config/includes.chroot/usr/share/plymouth/themes/tejasvi/progress_box.png"
copy_binary_file "${BRAND_DIR}/plymouth/progress_bar.png" "config/includes.chroot/usr/share/plymouth/themes/tejasvi/progress_bar.png"

# LightDM login screen & session
stage_unix_file "${BRAND_DIR}/tejasvi-session.desktop" "config/includes.chroot/usr/share/xsessions/tejasvi-session.desktop"
stage_unix_file "${BRAND_DIR}/lightdm-gtk-greeter.conf" "config/includes.chroot/etc/lightdm/lightdm-gtk-greeter.conf"
stage_unix_file "${BRAND_DIR}/50-tejasvi.conf" "config/includes.chroot/etc/lightdm/lightdm.conf.d/50-tejasvi.conf"

# Default LXQt desktop wallpaper & icons for new/live users
stage_unix_file "${BRAND_DIR}/lxqt-desktop-settings.conf" "config/includes.chroot/etc/skel/.config/pcmanfm-qt/lxqt/settings.conf"

# ProzillaOS-inspired UI theme suite (Openbox + LXQt + Picom + GTK3)
log "Injecting ProzillaOS-inspired Tejasvi-Prozilla UI theme suite..."
stage_unix_file "${BRAND_DIR}/ui/openbox-theme/themerc" \
  "config/includes.chroot/usr/share/themes/Tejasvi-Prozilla/openbox-3/themerc"
stage_unix_file "${BRAND_DIR}/ui/lxqt-theme/lxqt-panel.qss" \
  "config/includes.chroot/usr/share/lxqt/themes/tejasvi-prozilla/lxqt-panel.qss"
stage_unix_file "${BRAND_DIR}/ui/lxqt-theme/lxqt-notificationd.qss" \
  "config/includes.chroot/usr/share/lxqt/themes/tejasvi-prozilla/lxqt-notificationd.qss"
stage_unix_file "${BRAND_DIR}/ui/lxqt-theme/lxqt-runner.qss" \
  "config/includes.chroot/usr/share/lxqt/themes/tejasvi-prozilla/lxqt-runner.qss"
stage_unix_file "${BRAND_DIR}/ui/picom.conf" \
  "config/includes.chroot/etc/xdg/picom.conf"
stage_unix_file "${BRAND_DIR}/ui/picom.desktop" \
  "config/includes.chroot/etc/skel/.config/autostart/picom.desktop"
stage_unix_file "${BRAND_DIR}/ui/panel.conf" \
  "config/includes.chroot/etc/skel/.config/lxqt/panel.conf"
stage_unix_file "${BRAND_DIR}/ui/lxqt.conf" \
  "config/includes.chroot/etc/skel/.config/lxqt/lxqt.conf"
stage_unix_file "${BRAND_DIR}/ui/session.conf" \
  "config/includes.chroot/etc/skel/.config/lxqt/session.conf"
stage_unix_file "${BRAND_DIR}/ui/gtk3-settings.ini" \
  "config/includes.chroot/etc/skel/.config/gtk-3.0/settings.ini"
stage_unix_file "${BRAND_DIR}/ui/tejasvi-control.desktop" \
  "config/includes.chroot/usr/share/applications/tejasvi-control.desktop"
stage_unix_file "${BRAND_DIR}/ui/tejasvi-control.desktop" \
  "config/includes.chroot/etc/skel/Desktop/tejasvi-control.desktop"
chmod 0755 "config/includes.chroot/etc/skel/Desktop/tejasvi-control.desktop"

# Chroot hook to lock in Tejasvi OS branding, Prozilla UI defaults & activate Plymouth theme
mkdir -p config/hooks/normal
cat > config/hooks/normal/99-tejasvi-branding.hook.chroot <<'EOF'
#!/bin/sh
set -e

# Force Tejasvi OS identity in /usr/lib/os-release as well (overrides base-files)
if [ -f /etc/os-release ]; then
  cp -f /etc/os-release /usr/lib/os-release
fi

# Remove default Debian desktop base branding symlinks if present
if [ -f /usr/share/backgrounds/tejasvi/wallpaper.png ]; then
  mkdir -p /usr/share/desktop-base/active-theme/wallpaper/contents/images
  cp -f /usr/share/backgrounds/tejasvi/wallpaper.png /usr/share/desktop-base/active-theme/wallpaper/contents/images/1920x1080.png || true
fi

# Set Tejasvi-Prozilla as the system-wide default Openbox window theme
if [ -f /etc/xdg/openbox/rc.xml ]; then
  sed -i 's|<name>Clearlooks</name>|<name>Tejasvi-Prozilla</name>|g' /etc/xdg/openbox/rc.xml
  sed -i 's|<name>Onyx</name>|<name>Tejasvi-Prozilla</name>|g' /etc/xdg/openbox/rc.xml
fi

# Create clean Desktop quick-launch shortcuts from installed .desktop entries
mkdir -p /etc/skel/Desktop
for app in firefox-esr.desktop pcmanfm-qt.desktop kitty.desktop libreoffice-writer.desktop vlc.desktop; do
  if [ -f "/usr/share/applications/${app}" ]; then
    cp -f "/usr/share/applications/${app}" "/etc/skel/Desktop/${app}"
    chmod 0755 "/etc/skel/Desktop/${app}"
  fi
done

# Activate custom Tejasvi OS Plymouth boot splash theme and rebuild initramfs
if command -v plymouth-set-default-theme >/dev/null 2>&1; then
  plymouth-set-default-theme -R tejasvi || true
fi

# Enable LightDM graphical login manager, VMware guest tools & NetworkManager
systemctl enable lightdm.service 2>/dev/null || true
systemctl enable open-vm-tools.service 2>/dev/null || true
systemctl enable NetworkManager.service 2>/dev/null || true

# Clean package caches so the single-file ISO stays compact (< 2 GiB)
apt-get clean || true
rm -rf /var/cache/apt/archives/*.deb /var/lib/apt/lists/* || true
EOF
chmod 0755 config/hooks/normal/99-tejasvi-branding.hook.chroot

# Override ISOLINUX & GRUB bootloader themes and remove all "Debian" text
log "Customizing BIOS (ISOLINUX) and UEFI (GRUB) boot menus for Tejasvi OS..."
if [ -d /usr/share/live/build/bootloaders ]; then
  mkdir -p config/bootloaders
  cp -a /usr/share/live/build/bootloaders/isolinux config/bootloaders/isolinux 2>/dev/null || true
  cp -a /usr/share/live/build/bootloaders/grub-pc config/bootloaders/grub-pc 2>/dev/null || true

  if [ -d config/bootloaders/isolinux ]; then
    rm -f config/bootloaders/isolinux/splash.svg config/bootloaders/isolinux/splash.png
    cp -f "${BRAND_DIR}/splash-isolinux.png" config/bootloaders/isolinux/splash.png
    find config/bootloaders/isolinux -type f \( -name "*.cfg" -o -name "*.txt" \) -exec \
      sed -i \
        -e 's/Debian GNU\/Linux/Tejasvi OS/g' \
        -e 's/Debian Live/Tejasvi OS Live/g' \
        -e 's/Debian 12/Tejasvi OS 1.0/g' \
        -e 's/Live system/Tejasvi OS Live/g' \
        -e 's/Debian/Tejasvi OS/g' {} +
  fi

  for grub_dir in config/bootloaders/grub-pc config/bootloaders/grub-efi; do
    [ -d /usr/share/live/build/bootloaders/"$(basename "${grub_dir}")" ] && [ ! -d "${grub_dir}" ] && \
      cp -a /usr/share/live/build/bootloaders/"$(basename "${grub_dir}")" "${grub_dir}" 2>/dev/null || true
    if [ -d "${grub_dir}" ]; then
      rm -f "${grub_dir}/splash.svg" "${grub_dir}/splash.png"
      cp -f "${BRAND_DIR}/grub-bg.png" "${grub_dir}/splash.png"
      find "${grub_dir}" -type f -name "*.cfg" -exec \
        sed -i \
          -e 's/Debian GNU\/Linux/Tejasvi OS/g' \
          -e 's/Debian Live/Tejasvi OS Live/g' \
          -e 's/Debian 12/Tejasvi OS 1.0/g' \
          -e 's/Live system/Tejasvi OS Live/g' \
          -e 's/Debian/Tejasvi OS/g' {} +
    fi
  done
fi

log "Building Tejasvi OS ISO (logging to ${LOG_FILE})..."
# Maximize SquashFS compression for x86_64 so full GUI ISOs stay compact and under GitHub Releases' 2 GiB limit
export MKSQUASHFS_OPTIONS="-comp xz -b 1M -Xbcj x86"
lb build 2>&1 | tee "${LOG_FILE}"

ISO_FILE="$(find "${BUILD_DIR}" -maxdepth 1 -name '*.iso' -type f | head -n 1 || true)"
if [ -z "${ISO_FILE}" ]; then
  die "lb build finished, but no .iso image was found in ${BUILD_DIR}"
fi

log "Build complete: ${ISO_FILE}"
ls -lh "${ISO_FILE}"
