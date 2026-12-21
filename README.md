# Tejasvi OS

A lightweight, hardened, modular, Debian LTS-based Linux Operating System.

## Build Requirements
- Host: Debian/Ubuntu (or inside Docker/GitHub Actions)
- Packages: `live-build`, `git`, `make`, `qemu-system-x86`

## Architecture
- **Base:** Debian LTS, Btrfs + LUKS2
- **Hardening:** sysctl/nftables
- **Compat:** Wine, DXVK, VKD3D
- **Automation:** `tejasvi-ctl` CLI
