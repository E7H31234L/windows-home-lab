# Windows Home Lab Troubleshooting Guide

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
```

#### Problem: KVM not available
**Error**: `/dev/kvm: permission denied` or virtualization errors

**Solution**:
```bash
# Check KVM support
kvm-ok

# Enable virtualization in BIOS if needed
# Usually found under: Advanced -> CPU Configuration -> Intel VT-x/AMD-V
```

### VM Creation Issues

#### Problem: Base image not found
**Error**: `ERROR: Base image not found: /var/lib/libvirt/images/base/win11-base.qcow2`

**Solution**:
```bash
# Check available base images
ls -la /var/lib/libvirt/images/base/

# Create missing base image
./scripts/create-base/create-win11-base.sh
```

#### Problem: Disk creation fails
**Error**: `qemu-img: ...: No such file or directory`

**Solution**:
```bash
# Ensure directories exist
sudo mkdir -p /var/lib/libvirt/images/base
sudo mkdir -p /var/lib/libvirt/boot

# Set correct permissions
sudo chown -R libvirt-qemu:kvm /var/lib/libvirt
sudo chmod -R 750 /var/lib/libvirt
```

#### Problem: virt-install fails with XML errors
**Error**: `ERROR internal error: process exited while connecting to monitor`

**Solution**:
```bash
# Check available memory
free -h

# Reduce VM memory if insufficient
# Edit config/paths.conf:
DEFAULT_MEMORY="4096"  # Use 4GB instead of 8GB
```

### VM Boot Issues

#### Problem: VM boots to UEFI shell instead of Windows
**Cause**: Missing boot order or corrupted base image

**Solution**:
```bash
# Check VM configuration
virsh dumpxml <vm_name>

# Re-create VM with correct boot order
./scripts/create-vm/create-win11-client.sh --name <new_name>
```

#### Problem: No network connectivity in VM
**Symptoms**: Cannot access internet, no IP address

**Solution**:
```bash
# Check libvirt network
sudo virsh net-list --all

# Start default network if not running
sudo virsh net-start default

# Check DHCP on VM
virsh domiflist <vm_name>
```

#### Problem: VirtIO drivers not loading
**Symptoms**: Missing storage/network drivers in Windows setup

**Solution**:
1. In Windows setup, click "Load driver"
2. Browse to VirtIO ISO mounted drive
3. Select appropriate driver:
   - **Storage**: `vioscsi\w11\amd64`
   - **Network**: `viostor\w11\amd64`
4. Continue with installation

### Performance Issues

#### Problem: VM runs very slowly
**Symptoms**: High CPU usage, slow response times

**Solutions**:
```bash
# Check host CPU load
top
htop

# Enable KVM acceleration
# Edit VM XML:
virsh edit <vm_name>
# Ensure <cpu mode='host-passthrough'/> is set

# Optimize disk performance
# Add to virt-install options:
--cache none --io native
```

#### Problem: Out of memory errors
**Symptoms**: VM crashes, Windows blue screens

**Solution**:
```bash
# Check available memory
free -h

# Create VM with less memory
./scripts/create-vm/create-win11-client.sh --name test-vm
# Then manually edit:
virsh edit test-vm
# Change <memory unit='KiB'>4194304</memory> (4GB)
```

### Network Issues

#### Problem: Cannot access internet from VM
**Troubleshooting**:
```bash
# Check NAT forwarding
sudo iptables -t nat -L -n

# Check DNS forwarding
sudo systemctl status systemd-resolved

# Restart network services
sudo systemctl restart libvirtd
sudo virsh net-destroy default
sudo virsh net-start default
```

#### Problem: Port forwarding not working
**Solution**:
```bash
# Create network with port forwarding
sudo virsh net-destroy default
cat > custom-network.xml << EOF
<network>
  <name>default</name>
  <forward mode='nat'>
    <nat>
      <port start='22' end='22'/>
      <port start='3389' end='3389'/>
    </nat>
  </forward>
  <bridge name='virbr0' stp='on' delay='0'/>
  <ip address='192.168.122.1' netmask='255.255.255.0'>
    <dhcp>
      <range start='192.168.122.100' end='192.168.122.254'/>
    </dhcp>
  </ip>
</network>
EOF

sudo virsh net-define custom-network.xml
sudo virsh net-start default
```

### Disk Issues

#### Problem: Disk space running out
**Symptoms**: VM creation fails, slow performance

**Solution**:
```bash
# Check disk usage
df -h /var/lib/libvirt/

# Clean up old VMs
./scripts/utilities/cleanup-vms.sh --all

# Compress base images
sudo qemu-img convert -O qcow2 -c base.qcow2 base-compressed.qcow2
sudo mv base-compressed.qcow2 base.qcow2
```

#### Problem: Base image corruption
**Symptoms**: Child VMs fail to boot, file system errors

**Solution**:
```bash
# Check base image integrity
qemu-img check base/win11-base.qcow2

# Recreate base image if corrupted
./scripts/create-base/create-win11-base.sh

# Keep backups
sudo cp base/win11-base.qcow2 base/win11-base.qcow2.backup
```

### ISO Download Issues

#### Problem: Download fails or corrupted
**Solution**:
```bash
# Check internet connectivity
ping -c 3 8.8.8.8

# Use alternative mirror
./scripts/utilities/enhanced-downloader.sh 1  # Download VirtIO only

# Manual download
wget -O virtio-win.iso https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/archive-virtio/virtio-win-0.1.271-1/virtio-win.iso
```

#### Problem: aria2c not installed
**Solution**:
```bash
# Install aria2c
sudo apt install aria2c

# Or use wget as fallback
# Edit download script to use wget instead
```

### Advanced Troubleshooting

#### Debug Mode
```bash
# Enable libvirt logging
sudo virsh qemu-monitor-command <vm_name> --pretty

# View detailed VM info
virsh dominfo <vm_name>
virsh domblklist <vm_name>
virsh domiflist <vm_name>
```

#### Recovery Mode
```bash
# Boot VM in safe mode
virsh edit <vm_name>
# Add to <os> section:
<boot dev='hd'/>
<boot dev='cdrom'/>
<bootmenu enable='yes'/>

# Access VM console
virsh console <vm_name>
```

### Getting Help

#### Collect Debug Information
```bash
# Create system report
{
    echo "=== System Information ==="
    uname -a
    lsb_release -a
    free -h
    df -h /var/lib/libvirt/
    
    echo "=== Libvirt Status ==="
    systemctl status libvirtd --no-pager
    virsh version
    virsh nodeinfo
    
    echo "=== Network Status ==="
    ip addr show virbr0
    virsh net-list --all
} > system-report.txt
```

#### Log Locations
- **Libvirt logs**: `/var/log/libvirt/`
- **VM logs**: `/var/log/libvirt/qemu/<vm_name>.log`
- **System logs**: `journalctl -u libvirtd`

#### Support Resources
1. **Check this guide** for your specific issue
2. **Search GitHub issues** for similar problems
3. **Run pre-flight checks**: `./scripts/utilities/validate-environment.sh`
4. **Create issue** with debug information

---

🔧 **Tip**: Always test with a single VM first before creating multiple VMs. This helps isolate issues quickly.