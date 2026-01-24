#!/bin/bash
# List all Windows Home Lab VMs with status and details

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../common/validation.sh"

log_info "Scanning for Windows Home Lab VMs..."

echo
echo "=== Windows VM Inventory ==="
echo

# Get all VMs with 'Win' prefix
for vm in $(virsh list --all --name | grep -E "Win11-|WinSrv-" 2>/dev/null || true); do
    if [[ -n "$vm" ]]; then
        status=$(virsh list --all | grep "$vm" | awk '{print $2, $3}')
        
        # Get additional details
        memory=$(virsh dumpxml "$vm" 2>/dev/null | grep -o '<memory[^>]*>[^<]*' | sed 's/<memory[^>]*>//' | sed 's/<.*//' || echo "N/A")
        vcpus=$(virsh dumpxml "$vm" 2>/dev/null | grep -o '<vcpu[^>]*>[^<]*' | sed 's/<vcpu[^>]*>//' | sed 's/<.*//' || echo "N/A")
        
        # Determine VM type
        if [[ "$vm" =~ Win11- ]]; then
            vm_type="Windows 11 Client"
        elif [[ "$vm" =~ WinSrv- ]]; then
            vm_type="Windows Server"
        else
            vm_type="Unknown"
        fi
        
        echo "VM: $vm"
        echo "  Type: $vm_type"
        echo "  Status: $status"
        echo "  Memory: ${memory}KB"
        echo "  VCPUs: $vcpus"
        echo "  Disk: /var/lib/libvirt/images/${vm}.qcow2"
        echo
    fi
done

# Show summary
client_count=$(virsh list --all --name | grep -c "Win11-" || true)
server_count=$(virsh list --all --name | grep -c "WinSrv-" || true)
total_count=$((client_count + server_count))

echo "=== Summary ==="
echo "Windows 11 Clients: $client_count"
echo "Windows Servers: $server_count"
echo "Total VMs: $total_count"

if [[ $total_count -gt 0 ]]; then
    echo
    log_info "To manage VMs, use: virsh start|stop|undefine <vm_name>"
    echo "To cleanup all VMs, use: ./cleanup-vms.sh"
fi