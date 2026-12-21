#!/usr/bin/env bash
set -euo pipefail

echo "[+] Launching Tejasvi OS ISO in QEMU/KVM with VirtIO..."

ISO_PATH="${1:-build/live-image-amd64.hybrid.iso}"

if [ ! -f "$ISO_PATH" ]; then
  echo "[-] Error: ISO image not found at $ISO_PATH. Run 'make build' first." >&2
  exit 1
fi

qemu-system-x86_64 \
  -enable-kvm \
  -cpu host \
  -m 4G \
  -smp 4 \
  -cdrom "$ISO_PATH" \
  -boot d \
  -netdev user,id=net0,hostfwd=tcp::2222-:22 \
  -device virtio-net-pci,netdev=net0 \
  -device virtio-gpu-pci \
  -display sdl,gl=on
