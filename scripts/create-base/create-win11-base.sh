#!/bin/bash
##################################################################
# Create Windows 11 Base Image
# Author: Windows Home Lab Project
# Version: 2.0
# Description: Creates sysprepped Windows 11 base image
# Usage: ./create-win11-base.sh
##################################################################

set -euo pipefail  # Exit on error, undefined vars, pipe failures

# Import common functions and configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../common/validation.sh"
source "$SCRIPT_DIR/../common/config-loader.sh"

# Initialize platform detection and configuration
detect_full_platform
load_platform_config
export_config

##################################################################
# Configuration
##################################################################

WIN11_ISO="${LIBVIRT_BOOT_DIR}/${WIN11_ISO_NAME:-Win11_23H2_English_x64.iso}"
VIRTIO_ISO="${LIBVIRT_BOOT_DIR}/${VIRTIO_ISO_NAME:-virtio-win.iso}"
BASE_IMAGE_PATH="${LIBVIRT_BASE_DIR}/${WIN11_BASE_IMAGE:-win11-base.qcow2}"
BASE_DISK_SIZE="${WIN11_BASE_DISK_SIZE:-60G}"

# VM configuration for base creation
BASE_VM_NAME="win11-base-creation"
BASE_VM_MEMORY="${BASE_VM_MEMORY:-8192}"
BASE_VM_VCPUS="${BASE_VM_VCPUS:-4}"

##################################################################
# Environment Validation
##################################################################

log_info "Creating Windows 11 Base Image..."

# Validate environment
validate_environment || exit 1

# Validate directories
validate_directory "$LIBVIRT_BOOT_DIR" "Libvirt boot" || exit 1
validate_directory "$LIBVIRT_BASE_DIR" "Base images" || exit 1

# Validate ISOs
validate_iso "$WIN11_ISO" "Windows 11" || exit 1
validate_iso "$VIRTIO_ISO" "VirtIO drivers" || exit 1

# Check if base image already exists
if [[ -f "$BASE_IMAGE_PATH" ]]; then
    log_warn "Base image already exists: $BASE_IMAGE_PATH"
    read -p "Overwrite? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_info "Base image creation cancelled"
        exit 0
    fi
    sudo rm -f "$BASE_IMAGE_PATH"
fi

# Check available disk space
REQUIRED_SPACE_GB=80
AVAILABLE_SPACE_GB=$(df -BG "${LIBVIRT_BASE_DIR}" | awk 'NR==2 {print $4}' | sed 's/G//')

if [[ $AVAILABLE_SPACE_GB -lt $REQUIRED_SPACE_GB ]]; then
    log_error "Insufficient disk space. Required: ${REQUIRED_SPACE_GB}GB, Available: ${AVAILABLE_SPACE_GB}GB"
    exit 1
fi

# Clean up any existing base VM
if virsh dominfo "$BASE_VM_NAME" >/dev/null 2>&1; then
    log_warn "Removing existing base VM: $BASE_VM_NAME"
    virsh destroy "$BASE_VM_NAME" 2>/dev/null || true
    virsh undefine "$BASE_VM_NAME" --remove-all-storage 2>/dev/null || true
fi

##################################################################
# Base Image Creation
##################################################################

log_info "Creating base disk image: $BASE_IMAGE_PATH"

# Create base disk image
if ! sudo qemu-img create -f qcow2 "$BASE_IMAGE_PATH" "$BASE_DISK_SIZE" 2>/dev/null; then
    log_error "Failed to create base disk image"
    exit 1
fi

# Set proper ownership
set_vm_ownership "$BASE_IMAGE_PATH"

log_success "Base disk created successfully"

##################################################################
# VM Installation for Sysprep
##################################################################

log_info "Creating temporary VM for Windows installation..."

# Virt-install command array
VIRT_INSTALL_CMD=(
    sudo virt-install
    --name "$BASE_VM_NAME"
    --memory "$BASE_VM_MEMORY"
    --vcpus "$BASE_VM_VCPUS"
    --cpu host
    --machine "${DEFAULT_MACHINE:-q35}"
    --os-variant win11
    --disk "path=${BASE_IMAGE_PATH},format=qcow2,bus=virtio,cache=writeback"
    --disk "path=${WIN11_ISO},device=cdrom"
    --disk "path=${VIRTIO_ISO},device=cdrom"
    --network "network=${DEFAULT_NETWORK:-default},model=virtio"
    --graphics spice
    --boot uefi
    --tpm backend.type=emulator,backend.version=2.0,model=tpm-crb
    --wait 0  # Don't wait for installation to complete
)

# Execute virt-install
if ! "${VIRT_INSTALL_CMD[@]}"; then
    log_error "VM creation failed"
    sudo rm -f "$BASE_IMAGE_PATH"
    exit 1
fi

log_success "VM created successfully for Windows installation"

##################################################################
# User Instructions
##################################################################

log_info "Windows Installation Instructions:"
log_info "1. Connect to VM using virt-manager or spice client"
log_info "2. Install Windows 11 with standard settings"
log_info "3. Install VirtIO drivers from the second CD"
log_info "4. Run Windows Update to get latest patches"
log_info "5. Install any additional software needed for base image"
log_info "6. Run Sysprep for generalization:"
log_info "   - Open Command Prompt as Administrator"
log_info "   - Run: %windir%\\system32\\sysprep\\sysprep.exe"
log_info "   - Select: 'System Cleanup' -> 'Enter System Out-of-Box Experience (OOBE)'"
log_info "   - Check: 'Generalize'"
log_info "   - Select: 'Shutdown'"
log_info ""
log_info "After Windows shuts down, run this script again to finalize the base image"

# Wait for user to complete installation
log_info "Waiting for Windows installation to complete..."
log_info "Once Windows is installed and sysprep'd, press Enter to continue..."
read -r

##################################################################
# Base Image Finalization
##################################################################

# Clean up the temporary VM
log_info "Cleaning up temporary VM..."
virsh destroy "$BASE_VM_NAME" 2>/dev/null || true
virsh undefine "$BASE_VM_NAME" --remove-all-storage 2>/dev/null || true

# Compress and optimize the base image
log_info "Optimizing base image..."
TEMP_COMPRESSED="${BASE_IMAGE_PATH}.tmp"

if sudo qemu-img convert -O qcow2 -c "$BASE_IMAGE_PATH" "$TEMP_COMPRESSED"; then
    sudo mv "$TEMP_COMPRESSED" "$BASE_IMAGE_PATH"
    log_success "Base image optimized and compressed"
else
    log_warn "Base image compression failed, using uncompressed version"
    sudo rm -f "$TEMP_COMPRESSED"
fi

# Set base image to read-only
sudo chmod 444 "$BASE_IMAGE_PATH"

log_success "Windows 11 base image created successfully: $BASE_IMAGE_PATH"

# Display base image information
log_info "Base Image Details:"
log_info "  Path: $BASE_IMAGE_PATH"
log_info "  Size: $(du -h "$BASE_IMAGE_PATH" | cut -f1)"
log_info "  Format: $(qemu-img info "$BASE_IMAGE_PATH" | grep "file format" | awk '{print $3}')"
log_info ""
log_info "You can now create VMs from this base image using:"
log_info "  ./scripts/create-vm/create-win11-client.sh --name <vm_name>"

exit 0