# Windows Home Lab Administration Guide

## Table of Contents

- [Overview](#overview)
- [Installation](#installation)
- [Configuration](#configuration)
- [Operations](#operations)
- [Maintenance](#maintenance)
- [Troubleshooting](#troubleshooting)
- [Security](#security)

## Overview

The Windows Home Lab provides automated creation and management of disposable Windows VMs on Linux hosts using KVM/QEMU virtualization.

### System Architecture

```
Host System (Linux)
├── libvirt daemon (VM management)
├── QEMU/KVM (virtualization)
├── Base Images (read-only templates)
└── Child VMs (disposable instances)
```

## Installation

### Prerequisites

- Ubuntu 20.04+ or compatible Linux distribution
- Intel VT-x or AMD-V virtualization support
- Minimum 16GB RAM, 100GB storage
- sudo access for libvirt operations

### Setup Procedure

1. **Install Dependencies**
   ```bash
   sudo apt update && sudo apt install -y qemu-kvm libvirt-daemon-system virt-manager aria2c
   ```

2. **Configure User Access**
   ```bash
   sudo usermod -aG kvm,libvirt $USER
   newgrp libvirt
   ```

3. **Verify Installation**
   ```bash
   kvm-ok  # Should confirm KVM acceleration
   sudo systemctl status libvirtd  # Should be active
   ```

4. **Clone Repository**
   ```bash
   git clone https://github.com/E7H31234L/Windows-Home-Lab.git
   cd Windows-Home-Lab
   ```

## Configuration

### Default Settings

Configuration is managed through `config/paths.conf`:

| Setting | Default | Description |
|---------|---------|-------------|
| `DEFAULT_MEMORY` | `8192` | VM RAM in KB |
| `DEFAULT_VCPUS` | `4` | Virtual CPU cores |
| `DEFAULT_NETWORK` | `default` | libvirt network |
| `DEFAULT_MACHINE` | `q35` | Machine type |

### Customization

Edit `config/paths.conf` to customize:
- VM resource allocation
- Storage paths
- Network configuration
- ISO download locations

## Operations

### Base Image Management

Base images are read-only templates for creating VMs.

#### Create Base Images
```bash
# Windows 11 Client
./scripts/create-base/create-win11-base.sh

# Windows Server
./scripts/create-base/create-win-server-base.sh
```

#### Update Base Images
Re-run base creation scripts to update with latest security patches.

### VM Lifecycle Management

#### Create VMs
```bash
# Windows 11 Client
./scripts/create-vm/create-win11-client.sh --name "Test-VM"

# Windows Server
./scripts/create-vm/create-win-server.sh --name "AD-Server"
```

#### List VMs
```bash
./scripts/utilities/list-vms.sh
```

#### Remove VMs
```bash
# Remove all VMs
./scripts/utilities/cleanup-vms.sh --all

# Remove specific type
./scripts/utilities/cleanup-vms.sh --client
./scripts/utilities/cleanup-vms.sh --server
```

### ISO Management

#### Download Required ISOs
```bash
# VirtIO drivers (required)
./scripts/utilities/enhanced-downloader.sh 1

# Windows 11 ISO
./scripts/utilities/enhanced-downloader.sh 2

# Windows Server ISOs
./scripts/utilities/enhanced-downloader.sh 3  # Server 2025
./scripts/utilities/enhanced-downloader.sh 4  # Server 2022
./scripts/utilities/enhanced-downloader.sh 5  # Server 2019
```

## Maintenance

### Regular Tasks

#### Weekly
- Review VM disk usage: `df -h /var/lib/libvirt/`
- Clean up unused VMs: `./scripts/utilities/cleanup-vms.sh --all`

#### Monthly
- Update base images for security patches
- Backup base images before updates
- Review libvirt logs for issues

### Backup Procedures

#### Base Image Backup
```bash
sudo cp /var/lib/libvirt/images/base/win11-base.qcow2 \
       /var/lib/libvirt/images/base/win11-base-$(date +%Y%m%d).qcow2
```

#### Configuration Backup
```bash
cp -r config/ config-backup-$(date +%Y%m%d)/
```

### Performance Monitoring

#### Monitor VM Performance
```bash
# View VM stats
virsh dominfo <vm_name>

# Monitor libvirt
sudo journalctl -u libvirtd -f
```

#### Resource Optimization
- Use virtio-scsi for better I/O performance
- Enable CPU host passthrough for near-native performance
- Configure memory ballooning for dynamic allocation

## Troubleshooting

### Common Issues

#### Permission Errors
**Symptoms**: Permission denied, group membership errors

**Resolution**:
```bash
sudo usermod -aG kvm,libvirt $USER
newgrp libvirt
```

#### VM Boot Failures
**Symptoms**: VM fails to start, boot errors

**Resolution**:
1. Verify VirtIO drivers are installed
2. Check boot order in VM configuration
3. Ensure base image exists: `ls -la /var/lib/libvirt/images/base/`

#### Network Issues
**Symptoms**: No network connectivity in VMs

**Resolution**:
```bash
sudo virsh net-start default
sudo virsh net-autostart default
```

#### Storage Issues
**Symptoms**: Disk space errors, slow performance

**Resolution**:
1. Check available space: `df -h /var/lib/libvirt/`
2. Compress base images: `qemu-img convert -O qcow2 -c source.qcow2 compressed.qcow2`
3. Clean up old VMs and temporary files

### Debug Commands

#### libvirt Debugging
```bash
# List all VMs
virsh list --all

# VM details
virsh dominfo <vm_name>

# Console access
virsh console <vm_name>

# libvirt logs
sudo journalctl -u libvirtd -b
```

#### QEMU Monitoring
```bash
# Monitor QEMU processes
ps aux | grep qemu

# Check KVM modules
lsmod | grep kvm
```

## Security

### Security Principles

1. **Least Privilege** - Scripts run with minimal required permissions
2. **Isolation** - VMs use NAT networking by default
3. **Disposability** - All sensitive operations in temporary VMs
4. **Validation** - Input sanitization and error handling

### Security Hardening

#### Host Security
- Regular system updates: `sudo apt update && sudo apt upgrade`
- Firewall configuration: `sudo ufw enable`
- Audit user access: `sudo libvirtd --listen --tls-port`

#### VM Security
- Use isolated networks for sensitive testing
- Never bridge VMs to production networks
- Regularly update base images with security patches
- Encrypt sensitive test data

#### Access Control
- Restrict libvirt access to authorized users
- Use sudo for privileged operations
- Monitor libvirt access logs

### Incident Response

#### Security Incident Procedure
1. Isolate affected VMs: `virsh suspend <vm_name>`
2. Preserve evidence: `virsh dumpxml <vm_name> > incident-vm.xml`
3. Review logs: `sudo journalctl -u libvirtd --since "1 hour ago"`
4. Report according to organizational policy

#### Data Breach Response
1. Immediately destroy affected VMs: `virsh undefine --remove-all-storage <vm_name>`
2. Reset base images from clean backups
3. Rotate any compromised credentials
4. Audit all VMs created in the last 30 days

---

For additional support, see [Security Guide](security.md) and [Troubleshooting Guide](troubleshooting.md).