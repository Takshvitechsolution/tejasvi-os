FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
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
    curl \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /work
