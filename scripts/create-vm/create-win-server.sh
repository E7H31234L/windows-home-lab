#!/bin/bash
##################################################################
# Create Windows Server VM
# Author: Windows Home Lab Project
# Version: 2.0
# Description: Creates disposable Windows Server VMs from base image
# Usage: ./create-win-server.sh [--name VM_NAME]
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
# Configuration and Defaults
##################################################################

DEFAULT_VM_NAME="WinSrv"
DEFAULT_MEMORY="${DEFAULT_MEMORY:-8192}"
DEFAULT_VCPUS="${DEFAULT_VCPUS:-4}"
DEFAULT_MACHINE="${DEFAULT_MACHINE:-q35}"
DEFAULT_NETWORK="${DEFAULT_NETWORK:-default}"
BASE_IMAGE_NAME="${WIN_SERVER_BASE_IMAGE:-winsrv-base.qcow2}"

# Parse command line arguments
VM_NAME="$DEFAULT_VM_NAME"

while [[ $# -gt 0 ]]; do
    case $1 in
        --name)
            VM_NAME="$2"
            shift 2
            ;;
        --help|-h)
            echo "Usage: $0 [--name VM_NAME]"
            echo "  --name VM_NAME    Custom VM name (default: auto-generated)"
            echo "  --help, -h        Show this help message"
            exit 0
            ;;
        *)
            log_error "Unknown option: $1"
            exit 1
            ;;
    esac
done

# Sanitize VM name
if [[ "$VM_NAME" == "$DEFAULT_VM_NAME" ]]; then
    # Generate unique name with timestamp
    CURRENT_TIME=$(date +"%H-%M-%S")
    VM_NAME="${DEFAULT_VM_NAME}-${CURRENT_TIME}"
fi

# Validate VM name format
if [[ ! "$VM_NAME" =~ ^[a-zA-Z0-9_-]+$ ]]; then
    log_error "Invalid VM name format: $VM_NAME"
    log_error "VM names may only contain letters, numbers, underscores, and hyphens"
    exit 1
fi

# Check VM name length
if [[ ${#VM_NAME} -gt 50 ]]; then
    log_error "VM name too long (max 50 characters): $VM_NAME"
    exit 1
fi

# Check for existing VM
if virsh dominfo "$VM_NAME" >/dev/null 2>&1; then
    log_error "VM already exists: $VM_NAME"
    exit 1
fi

##################################################################
# Pre-flight Checks
##################################################################

log_info "Starting Windows Server VM creation..."
log_info "VM Name: $VM_NAME"
log_info "Base Image: $BASE_IMAGE_NAME"

# Validate environment
validate_environment || exit 1

# Validate base image
BASE_IMAGE="${LIBVIRT_BASE_DIR}/${BASE_IMAGE_NAME}"
validate_base_image "$BASE_IMAGE" "server" || exit 1

# Check available disk space
REQUIRED_SPACE_GB=50
AVAILABLE_SPACE_GB=$(df -BG "${LIBVIRT_CHILD_DIR}" | awk 'NR==2 {print $4}' | sed 's/G//')

if [[ $AVAILABLE_SPACE_GB -lt $REQUIRED_SPACE_GB ]]; then
    log_error "Insufficient disk space. Required: ${REQUIRED_SPACE_GB}GB, Available: ${AVAILABLE_SPACE_GB}GB"
    exit 1
fi

##################################################################
# VM Creation
##################################################################

# Create child disk image
CHILD_DISK="${LIBVIRT_CHILD_DIR}/${VM_NAME}.qcow2"

log_info "Creating child disk image: $CHILD_DISK"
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
# VM Installation
##################################################################

log_info "Installing VM with virt-install..."

# Virt-install command with proper quoting and validation
VIRT_INSTALL_CMD=(
    sudo virt-install
    --name "$VM_NAME"
    --memory "$DEFAULT_MEMORY"
    --vcpus "$DEFAULT_VCPUS"
    --cpu host
    --machine "$DEFAULT_MACHINE"
    --os-variant winserver2022
    --disk "path=${CHILD_DISK},format=qcow2,bus=virtio,cache=writeback,discard=unmap"
    --network "network=${DEFAULT_NETWORK},model=virtio"
    --graphics spice
    --boot uefi
    --tpm backend.type=emulator,backend.version=2.0,model=tpm-crb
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

log_success "Windows Server VM created successfully: $VM_NAME"

# Display VM information
log_info "VM Details:"
log_info "  Name: $VM_NAME"
log_info "  Memory: ${DEFAULT_MEMORY}MB"
log_info "  CPUs: $DEFAULT_VCPUS"
log_info "  Disk: $CHILD_DISK"
log_info ""
log_info "To connect to the VM:"
log_info "  virsh console $VM_NAME"
log_info ""
log_info "To manage the VM:"
log_info "  virsh start $VM_NAME    # Start if stopped"
log_info "  virsh shutdown $VM_NAME  # Graceful shutdown"
log_info "  virsh destroy $VM_NAME   # Force stop"
log_info "  virsh undefine $VM_NAME  # Remove (after shutdown)"

##################################################################
# Security Notes
##################################################################

log_info "Security Reminder:"
log_info "  - Never boot directly from base images"
log_info "  - Use isolated networks for sensitive testing"
log_info "  - Regularly update base images with security patches"
log_info "  - Ensure proper data backup before VM destruction"

exit 0