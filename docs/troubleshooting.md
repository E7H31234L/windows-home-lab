# Troubleshooting Guide

## 🔧 Common Issues and Solutions

### Installation & Setup

#### Problem: Permission Denied
**Error**: `ERROR: User not in kvm group` or `libvirt` group

**Solution**:
```bash
# Add user to required groups
sudo usermod -aG kvm,libvirt $USER

# Log out and log back in, or use:
newgrp libvirt

# Verify group membership
groups $USER
```

#### Problem: libvirt service not running
**Error**: `Failed to connect socket` or `libvirtd: error`

**Solution**:
```bash
# Start and enable services
sudo systemctl start libvirtd
sudo systemctl enable libvirtd
sudo systemctl start virtlogd
sudo systemctl enable virtlogd

# Check status
sudo systemctl status libvirtd
sudo systemctl status virtlogd

# Check if daemon is running
ps aux | grep libvirtd
```

#### Problem: KVM acceleration not available
**Error**: `KVM acceleration can NOT be used` or `/dev/kvm doesn't exist`

**Solution**:
```bash
# Check if KVM module is loaded
lsmod | grep kvm

# Load KVM modules (Intel)
sudo modprobe kvm-intel

# Load KVM modules (AMD)
sudo modprobe kvm-amd

# Verify KVM support
kvm-ok

# For permanent loading
echo 'kvm-intel' | sudo tee -a /etc/modules
# or
echo 'kvm-amd' | sudo tee -a /etc/modules
```

#### Problem: Network not working
**Error**: VMs cannot access internet or network

**Solution**:
```bash
# Check libvirt network status
sudo virsh net-list --all

# Start default network
sudo virsh net-start default
sudo virsh net-autostart default

# Check network configuration
sudo virsh net-dumpxml default

# Restart networking
sudo systemctl restart libvirtd
sudo virsh net-destroy default
sudo virsh net-start default

# Check DNS resolution in VM
# (From within VM)
nslookup google.com
```

### VM Creation Issues

#### Problem: Base image not found
**Error**: `Base image not found: /var/lib/libvirt/images/base/win11-base.qcow2`

**Solution**:
```bash
# Check if base directory exists
ls -la /var/lib/libvirt/images/base/

# If missing, create directory
sudo mkdir -p /var/lib/libvirt/images/base

# Set proper permissions
sudo chown -R libvirt-qemu:libvirt /var/lib/libvirt/images/base

# Create base image
./scripts/create-base/create-win11-base.sh

# Verify creation
ls -la /var/lib/libvirt/images/base/
```

#### Problem: ISO files missing
**Error**: `ISO not found` or download failures

**Solution**:
```bash
# Check downloaded ISOs
ls -la /var/lib/libvirt/boot/

# Download missing ISOs
./scripts/utilities/enhanced-downloader.sh 1  # VirtIO drivers
./scripts/utilities/enhanced-downloader.sh 2  # Windows 11 ISO

# Verify downloads
file /var/lib/libvirt/boot/*.iso

# Check disk space
df -h /var/lib/libvirt/boot/
```

#### Problem: VM creation fails at storage
**Error**: `Failed to create disk` or permission denied

**Solution**:
```bash
# Check storage pool
sudo virsh pool-list --all

# Check pool details
sudo virsh pool-dumpxml default

# Ensure correct permissions
sudo chown -R libvirt-qemu:libvirt /var/lib/libvirt/images/

# Check available space
df -h /var/lib/libvirt/images/

# Resize if necessary
sudo lvextend -r -l +100%FREE /dev/mapper/vg0-libvirt
```

### VM Runtime Issues

#### Problem: VM fails to start
**Error**: `internal error: process exited while connecting to monitor`

**Solution**:
```bash
# Check VM details
virsh dominfo <vm_name>

# Look for detailed errors
virsh start <vm_name> --verbose

# Check libvirt logs
sudo journalctl -u libvirtd -f

# Check QEMU process
ps aux | grep qemu

# Verify KVM is available
kvm-ok

# Try starting with different configuration
virsh edit <vm_name>
# Check machine type, memory, CPU settings
```

#### Problem: VM boots but no display
**Error**: Black screen or no video output

**Solution**:
```bash
# Check graphics configuration
virsh dumpxml <vm_name> | grep graphics

# Connect via console
virsh console <vm_name>

# Try VNC connection
virsh vncdisplay <vm_name>

# Update graphics settings
virsh edit <vm_name>
# Look for <graphics> section and ensure spice/vnc is configured
```

#### Problem: VM has no network access
**Error**: Cannot ping or connect to internet from VM

**Solution**:
```bash
# Check network interface in VM
virsh domiflist <vm_name>

# Verify network is active
sudo virsh net-list

# Restart libvirt network
sudo virsh net-destroy default
sudo virsh net-start default

# Check firewall rules
sudo ufw status
sudo iptables -L -n

# In VM, check network configuration
ip addr show
ip route show

# Restart networking in VM (Windows)
ipconfig /renew
```

#### Problem: Slow VM performance
**Symptoms**: VM is unresponsive, high CPU usage on host

**Solution**:
```bash
# Check host resources
top
htop
df -h

# Check VM resource usage
virsh domstats <vm_name>

# Enable KVM acceleration
# Edit VM XML to ensure <features><kvm/></features> is present
virsh edit <vm_name>

# Enable virtio drivers
# Ensure disk and network use virtio
virsh dumpxml <vm_name> | grep virtio

# Optimize disk I/O
# Use cache=none or cache=writeback for better performance
virsh edit <vm_name>
# Look for <driver name='qemu' type='qcow2' cache='writeback'/>
```

### Script Issues

#### Problem: Script fails with permission denied
**Error**: `Permission denied` or script won't execute

**Solution**:
```bash
# Make scripts executable
chmod +x scripts/*.sh
chmod +x scripts/*/*.sh

# Check script permissions
ls -la scripts/

# Verify shebang line
head -1 scripts/create-vm/create-win11-client.sh
# Should be: #!/bin/bash

# Run with bash explicitly if needed
bash scripts/create-vm/create-win11-client.sh
```

#### Problem: Script validation failures
**Error**: Input validation errors or missing dependencies

**Solution**:
```bash
# Check prerequisites
./scripts/common/validation.sh

# Verify configuration
cat config/paths.conf

# Check required commands
which qemu-img
which virsh
which kvm-ok

# Install missing dependencies
sudo apt install qemu-kvm libvirt-daemon-system virt-manager aria2c
```

### Storage and Disk Issues

#### Problem: Out of disk space
**Error**: `No space left on device` or disk full

**Solution**:
```bash
# Check disk usage
df -h
du -sh /var/lib/libvirt/images/*

# Clean up old VMs
./scripts/utilities/cleanup-vms.sh --all

# Compress base images
sudo qemu-img convert -O qcow2 -c /var/lib/libvirt/images/base/win11-base.qcow2 /var/lib/libvirt/images/base/win11-base-compressed.qcow2

# Move to backup and replace
sudo mv /var/lib/libvirt/images/base/win11-base.qcow2 /var/lib/libvirt/images/base/win11-base-backup.qcow2
sudo mv /var/lib/libvirt/images/base/win11-base-compressed.qcow2 /var/lib/libvirt/images/base/win11-base.qcow2

# Add more storage
sudo lvextend -r -l +50G /dev/mapper/vg0-libvirt
```

#### Problem: Disk corruption
**Error**: VM won't start due to disk errors

**Solution**:
```bash
# Check disk integrity
sudo qemu-img check /var/lib/libvirt/images/<vm_disk>.qcow2

# Try to repair
sudo qemu-img check -r all /var/lib/libvirt/images/<vm_disk>.qcow2

# If unrepairable, recreate from base
./scripts/create-vm/create-win11-client.sh --name <new_vm_name>
# Then copy data from old VM if accessible
```

## 🔍 Debug Commands

### System Diagnostics
```bash
# System information
uname -a
lscpu
free -h
df -h

# KVM support
kvm-ok
lsmod | grep kvm
ls -la /dev/kvm

# libvirt status
systemctl status libvirtd
virsh version
virsh node-info
```

### VM Diagnostics
```bash
# List all VMs
virsh list --all

# VM details
virsh dominfo <vm_name>
virsh dumpxml <vm_name>

# VM stats
virsh domstats <vm_name>
virsh domblkstat <vm_name>
virsh domifstat <vm_name>

# VM console
virsh console <vm_name>
```

### Network Diagnostics
```bash
# Network list
virsh net-list --all

# Network details
virsh net-dumpxml default
virsh net-info default

# Bridge information
brctl show
ip addr show virbr0

# NAT rules
sudo iptables -t nat -L -n
```

### Log Analysis
```bash
# System logs
journalctl -b
journalctl -u libvirtd -b

# libvirt logs
sudo tail -f /var/log/libvirt/libvirtd.log
sudo tail -f /var/log/libvirt/qemu/*.log

# VM logs
sudo tail -f /var/log/libvirt/qemu/<vm_name>.log

# dmesg for hardware issues
dmesg | grep -i kvm
dmesg | grep -i error
```

## 🚨 Emergency Procedures

### VM Recovery
```bash
# Force stop unresponsive VM
virsh destroy <vm_name>

# Save VM state for recovery
virsh save <vm_name> /tmp/<vm_name>_state.sav

# Restore from saved state
virsh restore /tmp/<vm_name>_state.sav

# Reset VM (force reboot)
virsh reset <vm_name>
```

### Data Recovery
```bash
# Mount VM disk image for data recovery
sudo modprobe nbd
sudo qemu-nbd -c /dev/nbd0 /var/lib/libvirt/images/<vm_disk>.qcow2
sudo mkdir /mnt/vm_recovery
sudo mount /dev/nbd0p1 /mnt/vm_recovery
# Copy data, then:
sudo umount /mnt/vm_recovery
sudo qemu-nbd -d /dev/nbd0
```

### Complete Reset
```bash
# Stop all VMs
virsh list --name | xargs -I {} virsh destroy {}

# Clean up all VMs
./scripts/utilities/cleanup-vms.sh --all --yes

# Recreate base images
./scripts/create-base/create-win11-base.sh

# Recreate VMs
./scripts/create-vm/create-win11-client.sh --name fresh_vm
```

## 📞 Getting Help

If you encounter issues not covered here:

1. **Check logs**: Review libvirt and system logs
2. **Verify prerequisites**: Ensure all requirements are met
3. **Try isolation**: Test with minimal configuration
4. **Document**: Note error messages and reproduction steps
5. **Search**: Check for similar issues in documentation

For additional support:
- [Security Guide](security.md)
- [Administration Guide](ADMINISTRATION.md)
- GitHub Issues: Report problems with detailed information