#!/bin/bash
##################################################################
# Create Windows 11 Client VM
# Author: Windows Home Lab Project
# Version: 2.1
# Description: Creates disposable Windows 11 VMs from base image
# Usage: ./create-win11-client.sh [--name CUSTOM_NAME]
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
# Parse Arguments
##################################################################

CUSTOM_NAME=""
while [[ $# -gt 0 ]]; do
    case $1 in
        --name)
            CUSTOM_NAME="$2"
            shift 2
            ;;
        -h|--help)
            echo "Windows 11 Client VM Creator"
            echo "Usage: $0 [--name CUSTOM_NAME]"
            echo "  --name    Use custom VM name instead of timestamp"
            echo "  --help    Show this help message"
            exit 0
            ;;
        *)
            log_error "Unknown option: $1"
            exit 1
            ;;
    esac
done

##################################################################
# Validate Environment and Generate VM Name
##################################################################

# Validate prerequisites
validate_environment || exit 1

# Generate and validate VM name
if [[ -n "$CUSTOM_NAME" ]]; then
    # Sanitize custom name
    CUSTOM_NAME=$(echo "$CUSTOM_NAME" | sed 's/[^a-zA-Z0-9_-]//g')
    if [[ -z "$CUSTOM_NAME" ]]; then
        log_error "Invalid VM name after sanitization"
        exit 1
    fi
    vm_name="$CUSTOM_NAME"
else
    vm_name=$(generate_vm_name "${CLIENT_PREFIX:-Win11}")
fi

# Validate VM name format
if [[ ! "$vm_name" =~ ^[a-zA-Z0-9_-]+$ ]]; then
    log_error "Invalid VM name format: $vm_name"
    log_error "VM names may only contain letters, numbers, underscores, and hyphens"
    exit 1
fi

# Check VM name length
if [[ ${#vm_name} -gt 50 ]]; then
    log_error "VM name too long (max 50 characters): $vm_name"
    exit 1
fi

# Check for existing VM
if virsh dominfo "$vm_name" >/dev/null 2>&1; then
    log_error "VM already exists: $vm_name"
    exit 1
fi

log_info "Creating Windows 11 Client VM: $vm_name"

##################################################################
# Validate Resources and Base Image
##################################################################

# Validate directories
validate_directory "$LIBVIRT_BOOT_DIR" "Libvirt boot"
validate_directory "$LIBVIRT_BASE_DIR" "Base images"
validate_directory "$LIBVIRT_CHILD_DIR" "Child VM images"

# Validate base image exists
BASE_IMAGE="${LIBVIRT_BASE_DIR}/${WIN11_BASE_IMAGE:-win11-base.qcow2}"
validate_base_image "$BASE_IMAGE" "win11" || exit 1

# Validate VirtIO drivers
VIRTIO_ISO="${LIBVIRT_BOOT_DIR}/${VIRTIO_ISO_NAME:-virtio-win.iso}"
if [[ ! -f "$VIRTIO_ISO" ]]; then
    log_error "VirtIO ISO not found: $VIRTIO_ISO"
    log_error "Please run: ./scripts/utilities/enhanced-downloader.sh 1"
    exit 1
fi

# Check available disk space
REQUIRED_SPACE_GB=50
AVAILABLE_SPACE_GB=$(df -BG "${LIBVIRT_CHILD_DIR}" | awk 'NR==2 {print $4}' | sed 's/G//')

if [[ $AVAILABLE_SPACE_GB -lt $REQUIRED_SPACE_GB ]]; then
    log_error "Insufficient disk space. Required: ${REQUIRED_SPACE_GB}GB, Available: ${AVAILABLE_SPACE_GB}GB"
    exit 1
fi

##################################################################
# Create Child Disk Image
##################################################################

CHILD_DISK="${LIBVIRT_CHILD_DIR}/${vm_name}.qcow2"
log_info "Creating child disk: $CHILD_DISK"

# Create child disk image
if ! sudo qemu-img create -f qcow2 -F qcow2 \
    -b "$BASE_IMAGE" \
    "$CHILD_DISK" 2>/dev/null; then
    log_error "Failed to create child disk image"
    exit 1
fi

# Verify disk creation
if ! qemu-img info "$CHILD_DISK" >/dev/null 2>&1; then
    log_error "Child disk image verification failed"
    exit 1
fi

log_success "Child disk created successfully"

# Set proper ownership
set_vm_ownership "$CHILD_DISK"

##################################################################
# VM Installation with virt-install
##################################################################

log_info "Starting VM creation with virt-install..."

# Build virt-install command array for safety
VIRT_INSTALL_CMD=(
    sudo virt-install
    --name "$vm_name"
    --memory "${DEFAULT_MEMORY:-8192}"
    --vcpus "${DEFAULT_VCPUS:-4}"
    --cpu "${DEFAULT_CPU:-host}"
    --machine "${DEFAULT_MACHINE:-q35}"
    --os-variant win11
    --disk "path=${CHILD_DISK},format=qcow2,bus=virtio,cache=writeback,discard=unmap"
    --disk "path=${VIRTIO_ISO},device=cdrom"
    --network "network=${DEFAULT_NETWORK:-default},model=${DEFAULT_NET_MODEL:-virtio}"
    --graphics "${DEFAULT_GRAPHICS:-spice}"
    --boot "${DEFAULT_BOOT:-uefi}"
    --tpm "${DEFAULT_TPM:-backend.type=emulator,backend.version=2.0,model=tpm-crb}"
    --noautoconsole
    --import
)

# Execute virt-install
if ! "${VIRT_INSTALL_CMD[@]}"; then
    log_error "VM installation failed"
    # Cleanup on failure
    sudo rm -f "$CHILD_DISK"
    exit 1
fi

log_success "Windows 11 Client VM created successfully: $vm_name"

# Display VM information
log_info "VM Details:"
log_info "  Name: $vm_name"
log_info "  Memory: ${DEFAULT_MEMORY:-8192}MB"
log_info "  CPUs: ${DEFAULT_VCPUS:-4}"
log_info "  Disk: $CHILD_DISK"
log_info ""
log_info "To connect to the VM:"
log_info "  virsh console $vm_name"
log_info ""
log_info "To manage the VM:"
log_info "  virsh start $vm_name    # Start if stopped"
log_info "  virsh shutdown $vm_name  # Graceful shutdown"
log_info "  virsh destroy $vm_name   # Force stop"
log_info "  virsh undefine $vm_name  # Remove (after shutdown)"

##################################################################
# Security Notes
##################################################################

log_info "Security Reminder:"
log_info "  - Never boot directly from base images"
log_info "  - Use isolated networks for sensitive testing"
log_info "  - Regularly update base images with security patches"
log_info "  - Ensure proper data backup before VM destruction"

exit 0