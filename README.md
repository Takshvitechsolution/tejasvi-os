# Tejasvi OS 🚀
> A Lightweight, Hardened, and Modular Debian-based Linux Distribution.

Tejasvi OS is designed for performance, security, and versatility. It serves as a minimal base that can be dynamically transformed into a hardened workstation, a high-performance server, or a cross-platform compatibility layer for Windows and macOS applications.

---

## 🏗️ Architecture & Features

### 🛡️ Security First
- **Hardened Kernel**: Strict `sysctl` configurations for network and memory protection.
- **Default-Deny Firewall**: `nftables` based zero-trust inbound policy.
- **Encrypted by Design**: Integrated support for LUKS2 and Btrfs subvolumes.

### 🧩 Modular Modes
- **Client Mode (Default)**: Full GUI, user-friendly LXQt desktop styled with a **ProzillaOS-inspired theme** (`Tejasvi-Prozilla` Openbox window theme, translucent `48px` slate-navy taskbar, `picom` rounded corners/shadows, `Arc-Dark` + `Papirus-Dark` icons) and **Tejasvi OS** branding across BIOS/UEFI boot menus, Plymouth boot splash, LightDM login screen, desktop wallpaper, and OS identity (`/etc/os-release`).
- **Pre-installed Versatile App Suite**: Firefox ESR, LibreOffice (Writer, Calc, Impress), VLC, Evince, Engrampa, FeatherPad, Kitty, Zsh, tmux, btop, Neofetch, GParted, GNOME Disks, CUPS printing, Podman, Python 3, Git, and NetworkManager — tuned to ship as a **single bootable ISO file**.
- **VMware Ready**: Includes `open-vm-tools` and `open-vm-tools-desktop` out of the box (auto-resize display, clipboard sharing, shared folders) plus `qemu-guest-agent`.
- **Server Mode**: Out-of-the-box support for Podman, Nginx, and Fail2Ban via `tejasvi-ctl enable-server`.
- **Compatibility Layer**: Seamlessly run Windows (`.exe`) via Wine/DXVK and macOS apps via Darling.

### ☁️ Cloud & VM Optimized
- **Auto-Detection**: `vm-detect.service` identifies the virtualization environment (KVM, VMware, VirtualBox) and enables only necessary guest agents.
- **CI/CD Build**: Automatic ISO generation via GitHub Actions.

---

## 🛠️ Getting Started

### 1. Build the ISO
You can build the ISO locally using a Debian-based host:
```bash
make build
```
Or download the latest pre-built ISO directly (no sign-in required):
- **Direct ISO:** https://github.com/Takshvitechsolution/tejasvi-os/releases/download/latest/tejasvi-os-amd64.iso
- **All Releases (with SHA-256 checksum & build log):** https://github.com/Takshvitechsolution/tejasvi-os/releases

### 2. Test in a VM
Run the built ISO in QEMU with VirtIO acceleration:
```bash
make test-vm
```

### 3. Using `tejasvi-ctl`
The core management utility for Tejasvi OS:

| Command | Description |
|---------|-------------|
| `tejasvi-ctl status` | View system health, security, and VM status. |
| `tejasvi-ctl enable-server` | Convert the OS into a production server. |
| `tejasvi-ctl enable-compat` | Setup Windows/macOS compatibility layers. |
| `tejasvi-ctl harden` | Re-apply security and firewall rules. |
| `tejasvi-ctl update` | Update system packages and security patches. |
| `tejasvi-ctl install-drivers`| Detect hardware and install necessary firmware/drivers. |

---

## 📂 Project Structure
- `config/`: System-wide configurations (Kernel, Firewall, Packages).
- `scripts/`: Build and management scripts.
- `.github/`: CI/CD pipelines.

---

## 🤝 Contributing
Tejasvi OS is built with the **DRY (Don't Repeat Yourself)** principle. Keep all additions modular and POSIX compliant.
