#!/bin/bash
##################################################################
# Create Windows 11 Client VM
# Author: Windows Home Lab Project
# Version: 2.0
# Description: Creates disposable Windows 11 VMs from base image
# Usage: ./create-win11-client.sh [--name CUSTOM_NAME]
##################################################################

set -euo pipefail  # Exit on error, undefined vars, pipe failures

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../common/validation.sh"

# Parse arguments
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
            exit 0
            ;;
        *)
            log_error "Unknown option: $1"
            exit 1
            ;;
    esac
done

# Validate prerequisites
validate_sudo
validate_groups
validate_directory "$LIBVIRT_BOOT_DIR" "Libvirt boot"
validate_directory "$LIBVIRT_BASE_DIR" "Base images"
validate_directory "$LIBVIRT_CHILD_DIR" "Child VM images"

# Generate VM name
if [[ -n "$CUSTOM_NAME" ]]; then
    vm_name="$CUSTOM_NAME"
else
    vm_name=$(generate_vm_name "$CLIENT_PREFIX")
fi

log_info "Creating Windows 11 Client VM: $vm_name"

# Validate base image exists
BASE_IMAGE="$LIBVIRT_BASE_DIR/$WIN11_BASE_IMAGE"
validate_base_image "$BASE_IMAGE" "win11"

# Create Windows 11 child disks
CHILD_DISK="$LIBVIRT_CHILD_DIR/${vm_name}.qcow2"
log_info "Creating child disk: $CHILD_DISK"

sudo qemu-img create -f qcow2 -F qcow2 \
  -b "$BASE_IMAGE" \
  "$CHILD_DISK"

# Verify Disk
log_info "Verifying disk creation..."
qemu-img info "$CHILD_DISK"


# Boot child VM with virt-install
VIRTIO_ISO="$LIBVIRT_BOOT_DIR/$VIRTIO_ISO_NAME"

log_info "Starting VM creation with virt-install..."
sudo virt-install \
  --name "$vm_name" \
  --memory "$DEFAULT_MEMORY" --vcpus "$DEFAULT_VCPUS" --cpu "$DEFAULT_CPU" \
  --machine "$DEFAULT_MACHINE" \
  --os-variant win11 \
  --disk path="$CHILD_DISK",format=qcow2,bus=sata,cache=none,discard=unmap \
  --disk path="$VIRTIO_ISO",device=cdrom \
  --network network="$DEFAULT_NETWORK",model="$DEFAULT_NET_MODEL" \
  --graphics "$DEFAULT_GRAPHICS" \
  --boot "$DEFAULT_BOOT" \
  --tpm "$DEFAULT_TPM" \
  --noautoconsole --import

log_success "Windows 11 Client VM created: $vm_name"
log_info "VM Status: $(get_vm_status "$vm_name")"

# Key points
# Never boot from the base image — always use the child.
# The -F qcow2 flag explicitly tells qemu-img the backing file format (safer).
# If you later move the base image, you’ll need to qemu-img rebase the children.




