#!/bin/bash
##################################################################
# Create Windows 11 Base Image
# Author: Windows Home Lab Project
# Version: 1.1
# Description: Creates sysprepped Windows 11 base image
# Usage: ./qemu-kvm_win_11_base.sh
##################################################################

set -euo pipefail  # Exit on error, undefined vars, pipe failures
##################################################################

# Prereqs (HOST Machine)
sudo apt-get update
sudo apt-get install -y \
  qemu-kvm libvirt-daemon-system virtinst ovmf virt-manager dialog spice-webdavd spice-vdagent

# Validate and install dependencies
validate_groups
ensure_directories

# Install required packages based on platform
case "$PACKAGE_MANAGER" in
    "apt")
        validate_command "qemu-kvm" "qemu-system-x86"
        validate_command "virt-install" "virtinst"
        validate_command "ovmf" "ovmf"
        validate_command "aria2c" "aria2"
        ;;
    "yum"|"dnf")
        validate_command "qemu-kvm" "qemu-kvm"
        validate_command "virt-install" "virt-install"
        validate_command "ovmf" "ovmf"
        validate_command "aria2c" "aria2"
        ;;
    "brew")
        validate_command "qemu" "qemu"
        ;;
    "winget")
        log_info "Windows dependencies should be installed manually via winget"
        ;;
esac

# Create variables to ISO directories (platform-dependent)
WIN11_ISO="$LIBVIRT_BOOT_DIR/$WIN11_ISO_NAME"
VIRTIO_ISO="$LIBVIRT_BOOT_DIR/$VIRTIO_ISO_NAME"

# Create Base Images
# Windows 11 empty base image
BASE_IMAGE_PATH="$LIBVIRT_BASE_DIR/$WIN11_BASE_IMAGE"
sudo qemu-img create -f qcow2 -o preallocation=metadata,lazy_refcounts=on \
  "$BASE_IMAGE_PATH" 80G

# Build the Windows 11 base (HOST Machine)
sudo virt-install \
  --name build-win11-base2 \
  --memory 8192 --vcpus 4 --cpu host \
  --machine q35 \
  --os-variant win11 \
  --graphics spice \
  --boot uefi \
  --tpm backend.type=emulator,backend.version=2.0,model=tpm-crb \
  --controller type=scsi,model=virtio-scsi \
  --disk path=/var/lib/libvirt/images/base/win11-base2.qcow2,format=qcow2,bus=sata,cache=none,discard=unmap \
  --disk path="$VIRTIO_ISO",device=cdrom \
  --cdrom "$WIN11_ISO" \
  --network network=default,model=virtio \
  --channel unix,target.type=virtio,name=org.qemu.guest_agent.0
 
# Windows 11 Setup (Inside VM-Windows11):
# 1. When disks aren’t visible, click Load driver → browse the VirtIO ISO drive.
# 2. Load Stor driver from vioscsi\w11\amd64 (or viostor\w11\amd64 if using virtio‑blk).
# 3. Proceed with install.
# 4. After first login, from the VirtIO ISO run virtio-win-guest-tools.exe (installs NetKVM, Balloon, QEMU Guest Agent, etc.).
# 5. Apply minimal baseline tweaks/updates you want baked into the gold image.
# 6. Generalize base, Open admin PowerShell and run cmd below (then wait for vm to power off): 
#    C:\Windows\System32\Sysprep\Sysprep.exe /generalize /oobe /shutdown /mode:vm
#
# Post Windows 11 Setup (HOST Machine)
# (Optional) compact/compress
# sudo qemu-img convert -O qcow2 -c /var/lib/libvirt/images/base/win11-base.qcow2 \
#  /var/lib/libvirt/images/base/win11-base.comp2.qcow2 && \
 sudo mv /var/lib/libvirt/images/base/win11-base.comp2.qcow2 /var/lib/libvirt/images/base/win11-base.qcow2

# Lock it read-only (HOST Machine)
# sudo chown libvirt-qemu:kvm /var/lib/libvirt/images/base/win11-base.qcow2
# sudo chmod 0444 /var/lib/libvirt/images/base/win11-base.qcow2
# (Optional, extra hardening; root needed to toggle later)
# sudo chattr +i /var/lib/libvirt/images/base/win11-base.qcow2

# NOTES:
# 1. Never boot a VM from the base after you lock it. Always create per‑VM children (backing files) for day‑to‑day use.
# 2. Keep the VirtIO ISO mounted during install so you can load storage + network drivers and install the QEMU Guest Agent.
# 3. If --os-variant isn’t recognized on your distro, query available IDs: osinfo-query os | grep -i windows.
