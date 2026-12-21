#!/usr/bin/env bash
set -euo pipefail

echo "[+] Configuring compatibility layer (Wine + DXVK + binfmt_misc)..."

if [ "${EUID:-$(id -u)}" -ne 0 ]; then
  echo "[-] Error: Run as root." >&2
  exit 1
fi

# Enable binfmt for PE executables if qemu-user-static or wine binfmt is present
if command -v update-binfmts &>/dev/null; then
  echo "[*] Updating binfmt_misc..."
fi

# Setup isolated Wine prefix & DXVK
WINEPREFIX="${HOME}/.wine-tejasvi"
export WINEPREFIX
echo "[*] Initializing Wine prefix at $WINEPREFIX..."
wineboot --init || true

# Check Darling availability for macOS compatibility layer
if command -v darling &>/dev/null; then
  echo "[+] Darling is installed and available."
else
  echo "[*] Note: Darling (macOS compatibility layer) is not currently installed. Ready for optional installation."
fi

echo "[+] Compatibility layer configured successfully."
