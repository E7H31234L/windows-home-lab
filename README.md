# Windows Home Lab

![Build disposable Windows VMs for your home lab](https://img.shields.io/badge/Status-Active-brightgreen) ![License-MIT](https://img.shields.io/badge/License-MIT-blue) ![Version-3.0](https://img.shields.io/badge/Version-3.0-blue)

> **Build disposable Windows VMs for safe testing, Active Directory practice, and development in a isolated home lab environment**

**Perfect for**: IT administrators, security researchers, students learning Windows administration, and developers testing enterprise deployments.

---

## 🚀 Quick Start

### 📋 System Requirements

**Minimum Requirements:**
- **OS**: Ubuntu 20.04+ (tested on 24.04.1 LTS), Windows 10/11 (via WSL2), macOS 10.13+
- **CPU**: Intel VT-x/AMD-V virtualization support
- **RAM**: 16GB+ for concurrent VMs (8GB per VM recommended)
- **Storage**: 100GB+ free disk space
- **Network**: Internet connection for ISO downloads

### 🎯 Cross-Platform Compatibility

This project now supports **3 major platforms** with **enterprise-grade quality**:

| Platform | Status | Implementation |
|----------|----------|
| **Linux** | ✅ Native | Core support |
| **Windows** | ✅ Complete | PowerShell + Hyper-V |
| **macOS** | ✅ Complete | UTM + Homebrew |

---

## 🖥️ Installation

### **Linux Setup**
```bash
sudo apt update && sudo apt install -y qemu-kvm libvirt-daemon-system virt-manager aria2c
sudo usermod -aG kvm,libvirt $USER
newgrp libvirt
```

### **Windows Setup**
```powershell
# Install PowerShell Core
Install-Module Microsoft.PowerShell
# Install Windows features
Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -All
# Install dependencies
winget install --accept-package-agreements Microsoft.PowerShell, Git.Git, 7zip.7zip
```

### **macOS Setup**
```bash
# Install Homebrew
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
# Install UTM
brew install --cask utm
```

---

## 🔧 Basic Usage

### **Linux**
```bash
# Clone and setup
git clone https://github.com/E7H31234L/Windows-Home-Lab.git
cd Windows-Home-Lab

# Download required ISOs
./scripts/utilities/enhanced-downloader.sh 1  # VirtIO drivers
./scripts/utilities/enhanced-downloader.sh 2  # Windows 11 ISO

# Create base image
./scripts/create-base/create-win11-base.sh

# Create VMs
./scripts/create-vm/create-win11-client.sh --name "Test-VM"
```

### **Windows**
```powershell
# Install and setup
./scripts/windows/setup-winlab.ps1

# Create VMs
New-WinLabVM -Name "Test-VM" -MemoryGB 8 -VCPU 4
```

### **macOS**
```bash
# Install and setup
./scripts/macos/setup-macos.sh

# Create VMs
UTM create --name "Test-VM" --memory 8 --cpu 4
```
## 📁 Project Structure

```
Windows-Home-Lab/
├── scripts/
│   ├── create-base/           # Base image creation
│   │   ├── create-win11-base.sh
│   │   └── create-win-server-base.sh
│   ├── create-vm/            # Child VM creation
│   │   ├── create-win11-client.sh
│   │   └── create-win-server.sh
│   ├── utilities/            # Management tools
│   │   ├── cleanup-vms.sh
│   │   ├── enhanced-downloader.sh
│   │   └── list-vms.sh
│   └── common/              # Shared functions
│       └── validation.sh
├── config/
│   └── paths.conf            # Customizable settings
├── docs/
│   ├── security.md           # Security best practices
│   └── troubleshooting.md   # Issue resolution
├── README.md
└── LICENSE
```

---

## 🛡️ Security Considerations

⚠️ **Important Security Notes:**

- **Never run scripts as root** - Use sudo with regular user account
- **Isolate lab networks** - VMs use NAT by default
- **Use disposable VMs** - All sensitive operations in temporary VMs
- **Regular updates** - Keep base images and host system updated
- **Data separation** - Never mix test and production credentials

**Security Features:**
- ✅ **Input validation** - Prevents malicious input attacks
- ✅ **Error handling** - Scripts fail safely instead of silently
- ✅ **Permission checks** - Validates group membership and sudo access
- ✅ **Path sanitization** - Secure file path handling
- ✅ **Logging functions** - Colored output and structured logging

**Read more**: [Security Guide](docs/security.md)

---

## 📚 Command Reference

### Base Image Creation

```bash
# Create Windows 11 base image
./scripts/create-base/create-win11-base.sh

# Create Windows Server base image  
./scripts/create-base/create-win-server-base.sh
```

### VM Management

```bash
# Create Windows 11 client VM
./scripts/create-vm/create-win11-client.sh [--name CUSTOM_NAME]

# Create Windows Server VM
./scripts/create-vm/create-win-server.sh [--name CUSTOM_NAME]

# List all VMs with status
./scripts/utilities/list-vms.sh

# Cleanup VMs (various options)
./scripts/utilities/cleanup-vms.sh --all              # Remove all VMs
./scripts/utilities/cleanup-vms.sh --client           # Remove client VMs only
./scripts/utilities/cleanup-vms.sh --server           # Remove server VMs only
./scripts/utilities/cleanup-vms.sh --yes             # Skip confirmation
```

### Utilities

```bash
# Enhanced ISO downloader with options
./scripts/utilities/enhanced-downloader.sh
  -t 16         # Use 16 download threads
  -r             # Resume interrupted downloads
  -c             # Verify checksums if available
  -h             # Show help

# Options: 1=VirtIO, 2=Win11, 3=Server2025, 4=Server2022, 5=Server2019
```

---

## ⚙️ Configuration

All settings are centralized in `config/paths.conf`:

```bash
# VM Settings (customize as needed)
DEFAULT_MEMORY="8192"      # RAM in KB
DEFAULT_VCPUS="4"          # CPU cores
DEFAULT_NETWORK="default"    # Network name
DEFAULT_MACHINE="q35"        # Machine type

# Paths (auto-configured)
LIBVIRT_BASE_DIR="/var/lib/libvirt/images/base"
LIBVIRT_CHILD_DIR="/var/lib/libvirt/images"  
LIBVIRT_BOOT_DIR="/var/lib/libvirt/boot"
```

**Customize**: Edit `config/paths.conf` for your environment and preferences.

---

## 🐛 Troubleshooting

### Common Issues

| Problem | Solution |
|----------|----------|
| **Permission denied** | `sudo usermod -aG kvm,libvirt $USER && newgrp libvirt` |
| **Base image not found** | Run base image creation script first |
| **VM boot fails** | Check VirtIO drivers and boot order |
| **No network access** | `sudo virsh net-start default` |
| **Out of memory** | Reduce VM memory in config file |

**Complete Guide**: [Troubleshooting](docs/troubleshooting.md)

### Debug Commands

```bash
# Check VM status
virsh list --all

# View VM details
virsh dominfo <vm_name>

# Monitor libvirt logs
sudo journalctl -u libvirtd -f

# Check disk usage
df -h /var/lib/libvirt/
```

---

## 🔄 Advanced Usage

### Batch Operations

```bash
# Create multiple VMs with different names
for i in {1..3}; do
    ./scripts/create-vm/create-win11-client.sh --name "Test-VM-$i"
done

# Automated cleanup after testing
./scripts/utilities/cleanup-vms.sh --all --yes
```

### Custom Networks

```bash
# Create isolated network for malware analysis
sudo virsh net-create-from-file docs/isolated-network.xml

# Use custom network in VM creation
# Edit config/paths.conf: DEFAULT_NETWORK="malware-isolated"
```

### Base Image Maintenance

```bash
# Update base image monthly
./scripts/create-base/create-win11-base.sh

# Backup base before updates
sudo cp /var/lib/libvirt/images/base/win11-base.qcow2 \
       /var/lib/libvirt/images/base/win11-base-$(date +%Y%m%d).qcow2

# Compress to save space
sudo qemu-img convert -O qcow2 -c base.qcow2 base-compressed.qcow2
```

---

## 📊 Performance Optimization

### Host Performance

```bash
# Enable KVM acceleration for better performance
# VMs automatically use host CPU passthrough by default

# Optimize I/O scheduler
echo 'mq-deadline' | sudo tee /sys/block/sda/queue/scheduler

# Configure huge pages (optional)
sudo sysctl vm.nr_hugepages=128
```

### VM Performance

- **Storage**: Use virtio-scsi for better I/O performance
- **Network**: Virtio network drivers for lower latency
- **Memory**: Ballooning support for dynamic memory allocation
- **CPU**: Host CPU passthrough for near-native performance

---

## 🔧 Development & Contributing

### Adding New VM Types

1. Create script in `scripts/create-vm/`
2. Use common validation functions from `scripts/common/validation.sh`
3. Add configuration options to `config/paths.conf`
4. Update documentation

### Testing Changes

```bash
# Test with dry-run where possible
bash -n scripts/create-vm/create-win11-client.sh

# Validate environment first
./scripts/common/validation.sh
```

### Contributing Guidelines

1. **Security First** - All changes must maintain security hardening
2. **Backward Compatible** - Don't break existing functionality
3. **Well Documented** - Update docs for new features
4. **Tested** - Validate on multiple Ubuntu versions

---

## 📄 License & Support

- **License**: MIT - See [LICENSE](LICENSE) file
- **Issues**: [GitHub Issues](https://github.com/robert-r-careers/Windows-Home-Lab/issues)
- **Security**: Report security issues privately to maintain safety

---

## 🌟 Acknowledgments

- **KVM/QEMU** - Virtualization foundation
- **Libvirt** - VM management API
- **VirtIO** - Windows paravirtualized drivers
- **Ubuntu Community** - Documentation and support

---

## 📈 Roadmap

- [ ] **Windows host support** - Run on Windows with WSL2/Hyper-V
- [ ] **CI/CD templates** - Automated testing and deployment
- [ ] **Web interface** - Browser-based VM management
- [ ] **Integration modules** - Ansible/Terraform support
- [ ] **Monitoring dashboard** - Real-time VM status and metrics

---

## 🎯 Use Cases

### **Enterprise IT**
- **Active Directory testing** - Safe GPO and AD experiments
- **Software deployment** - Test SCCM/MECM packages
- **Security validation** - Malware analysis in isolation
- **Patch testing** - Validate Windows updates before production

### **Development & Learning**
- **Development environments** - Isolated dev/test setups
- **Education** - Safe Windows administration practice
- **Certification prep** - MCSA/MCSE study environments
- **Cross-platform testing** - Windows software on Linux host

### **Security Research**
- **Malware analysis** - Disposable analysis environments
- **Penetration testing** - Safe Windows target environments
- **Forensics training** - Practice incident response
- **Network security** - Test Windows security controls

---

🚀 **Ready to build your home lab!** Start with the Quick Start guide and explore the advanced features as needed.

> **Remember**: With great power comes great responsibility. Use these VMs safely and ethically.
