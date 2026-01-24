#!/bin/bash
# Safely remove Windows Home Lab VMs with confirmation

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../common/validation.sh"

show_help() {
    echo "Windows Home Lab VM Cleanup Utility"
    echo
    echo "Usage: $0 [OPTIONS] [VM_NAME]"
    echo
    echo "Options:"
    echo "  -a, --all     Remove ALL Windows Home Lab VMs"
    echo "  -c, --client  Remove only Windows 11 client VMs"
    echo "  -s, --server  Remove only Windows Server VMs"
    echo "  -y, --yes     Skip confirmation prompts"
    echo "  -h, --help    Show this help message"
    echo
    echo "Examples:"
    echo "  $0 --all              Remove all VMs with confirmation"
    echo "  $0 --all --yes          Remove all VMs without confirmation"
    echo "  $0 --client             Remove only client VMs"
    echo "  $0 WinSrv-14-32-15  Remove specific VM"
}

# Parse arguments
REMOVE_ALL=false
REMOVE_CLIENT=false
REMOVE_SERVER=false
SKIP_CONFIRM=false
SPECIFIC_VM=""

while [[ $# -gt 0 ]]; do
    case $1 in
        -a|--all)
            REMOVE_ALL=true
            shift
            ;;
        -c|--client)
            REMOVE_CLIENT=true
            shift
            ;;
        -s|--server)
            REMOVE_SERVER=true
            shift
            ;;
        -y|--yes)
            SKIP_CONFIRM=true
            shift
            ;;
        -h|--help)
            show_help
            exit 0
            ;;
        -*)
            log_error "Unknown option: $1"
            show_help
            exit 1
            ;;
        *)
            if [[ -z "$SPECIFIC_VM" ]]; then
                SPECIFIC_VM="$1"
            else
                log_error "Multiple VM names specified"
                exit 1
            fi
            shift
            ;;
    esac
done

# Get list of VMs to remove
get_vms_to_remove() {
    local vms=()
    
    if [[ -n "$SPECIFIC_VM" ]]; then
        vms+=("$SPECIFIC_VM")
    elif [[ "$REMOVE_ALL" == "true" ]]; then
        vms+=($(virsh list --all --name | grep -E "Win11-|WinSrv-" 2>/dev/null || true))
    elif [[ "$REMOVE_CLIENT" == "true" ]]; then
        vms+=($(virsh list --all --name | grep "Win11-" 2>/dev/null || true))
    elif [[ "$REMOVE_SERVER" == "true" ]]; then
        vms+=($(virsh list --all --name | grep "WinSrv-" 2>/dev/null || true))
    fi
    
    echo "${vms[@]}"
}

VMs_to_remove=($(get_vms_to_remove))

if [[ ${#VMs_to_remove[@]} -eq 0 ]]; then
    log_warn "No VMs found matching criteria"
    exit 0
fi

# Show what will be removed
echo
echo "=== VMs to be Removed ==="
for vm in "${VMs_to_remove[@]}"; do
    status=$(virsh list --all | grep "$vm" | awk '{print $2, $3}')
    echo "VM: $vm (Status: $status)"
done

echo
echo "=== Disks to be Removed ==="
for vm in "${VMs_to_remove[@]}"; do
    disk_path="/var/lib/libvirt/images/${vm}.qcow2"
    if [[ -f "$disk_path" ]]; then
        echo "Disk: $disk_path"
    else
        echo "Disk: $disk_path (not found)"
    fi
done

# Confirmation
if [[ "$SKIP_CONFIRM" != "true" ]]; then
    echo
    read -p "Remove ${#VMs_to_remove[@]} VM(s)? This action cannot be undone. (y/N): " -n 1 -r
    echo
    
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_info "Operation cancelled"
        exit 0
    fi
fi

# Perform cleanup
log_info "Starting VM cleanup..."

for vm in "${VMs_to_remove[@]}"; do
    log_info "Processing VM: $vm"
    
    # Stop VM if running
    if virsh list | grep -q "$vm"; then
        log_info "Stopping VM: $vm"
        virsh shutdown "$vm" || log_warn "Failed to shutdown VM gracefully"
        
        # Wait for shutdown or force
        local count=0
        while virsh list | grep -q "$vm" && [[ $count -lt 30 ]]; do
            sleep 2
            ((count++))
        done
        
        if virsh list | grep -q "$vm"; then
            log_warn "Forcing shutdown: $vm"
            virsh destroy "$vm" || log_error "Failed to destroy VM"
        fi
    fi
    
    # Undefine VM
    if virsh list --all | grep -q "$vm"; then
        log_info "Undefining VM: $vm"
        virsh undefine "$vm" || log_error "Failed to undefine VM"
    fi
    
    # Remove disk
    local disk_path="/var/lib/libvirt/images/${vm}.qcow2"
    if [[ -f "$disk_path" ]]; then
        log_info "Removing disk: $disk_path"
        sudo rm -f "$disk_path" || log_error "Failed to remove disk"
    fi
done

log_success "Cleanup completed. Removed ${#VMs_to_remove[@]} VM(s)"