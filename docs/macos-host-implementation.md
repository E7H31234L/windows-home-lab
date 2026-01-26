# macOS Host Support - Implementation Plan

## 🎯 Overview

Extend Windows Home Lab to support macOS hosts using UTM/QEMU as primary virtualization backend, with options for Parallels Desktop and VMware Fusion integration.

---

## 🏗️ Architecture

### Technology Stack
- **UTM 4.0+** - QEMU frontend for Apple Silicon and Intel Macs
- **Zsh** - Native macOS shell
- **Homebrew** - Package management
- **Python 3.8+** - Advanced scripting and automation
- **Swift** (optional) - Native macOS applications

### Directory Structure
```
macos-host/
├── scripts/
│   ├── common/              # Shared Zsh/Python modules
│   │   ├── validation.zsh
│   │   ├── logging.zsh
│   │   └── config.zsh
│   ├── create-base/         # Base image creation
│   │   ├── create-win11-base.zsh
│   │   └── create-win-server-base.zsh
│   ├── create-vm/          # VM creation
│   │   ├── create-win11-vm.zsh
│   │   └── create-win-server-vm.zsh
│   └── utilities/          # Management tools
│       ├── download-isos.zsh
│       ├── list-vms.zsh
│       └── cleanup-vms.zsh
├── python/
│   ├── winlab/             # Python package
│   │   ├── __init__.py
│   │   ├── vm_manager.py
│   │   ├── utm_interface.py
│   │   └── config.py
│   └── tools/              # Advanced tools
│       ├── monitor.py
│       └── web_interface.py
├── config/
│   └── paths-config.zsh     # macOS-specific configuration
├── install/                 # Installation scripts
│   ├── install-dependencies.zsh
│   └── setup-winlab.zsh
└── docs/
    ├── macos-setup.md
    ├── utm-configuration.md
    └── troubleshooting-macos.md
```

---

## 🔧 Core Zsh Modules

### validation.zsh
```zsh
#!/bin/zsh
# Windows Home Lab Validation Module for macOS

autoload colors; colors

function log_info() {
    echo "${fg[blue]}[INFO]${reset_color} $1"
}

function log_warn() {
    echo "${fg[yellow]}[WARN]${reset_color} $1"
}

function log_error() {
    echo "${fg[red]}[ERROR]${reset_color} $1"
}

function log_success() {
    echo "${fg[green]}[SUCCESS]${reset_color} $1"
}

function check_macos_version() {
    local version=$(sw_vers -productVersion)
    local major=$(echo $version | cut -d. -f1)
    
    if [[ $major -lt 11 ]]; then
        log_error "macOS 11.0+ required. Found: $version"
        return 1
    fi
    
    log_success "macOS version: $version"
    return 0
}

function check_utm_installed() {
    if [[ -d "/Applications/UTM.app" ]]; then
        log_success "UTM is installed"
        return 0
    else
        log_error "UTM is not installed"
        log_info "Install with: brew install --cask utm"
        return 1
    fi
}

function check_homebrew() {
    if command -v brew &> /dev/null; then
        log_success "Homebrew is installed"
        return 0
    else
        log_error "Homebrew is not installed"
        log_info "Install with: /bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\""
        return 1
    fi
}

function check_virtualization() {
    if [[ $(sysctl -n hw.optional.arm64 2>/dev/null) == 1 ]]; then
        log_success "Apple Silicon detected - Virtualization available"
        return 0
    elif [[ $(sysctl -n machdep.cpu.features) == *"VMX"* ]]; then
        log_success "Intel Mac with VT-x detected"
        return 0
    else
        log_error "Virtualization not available on this Mac"
        return 1
    fi
}

function validate_macos_environment() {
    log_info "Validating macOS environment..."
    
    local failed=0
    
    check_macos_version || ((failed++))
    check_homebrew || ((failed++))
    check_utm_installed || ((failed++))
    check_virtualization || ((failed++))
    
    if [[ $failed -gt 0 ]]; then
        log_error "Environment validation failed ($failed issues)"
        return 1
    fi
    
    log_success "Environment validation completed"
    return 0
}
```

### logging.zsh
```zsh
#!/bin/zsh
# Windows Home Lab Logging Module for macOS

WINLAB_LOG_DIR="$HOME/Library/Logs/WinLab"

function setup_logging() {
    mkdir -p "$WINLAB_LOG_DIR"
    
    local log_file="$WINLAB_LOG_DIR/winlab-$(date +%Y%m%d).log"
    echo "=== Windows Home Lab Session: $(date) ===" >> "$log_file"
    
    export WINLAB_CURRENT_LOG="$log_file"
}

function write_log() {
    local level=$1
    local message=$2
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    
    # Console output
    case $level in
        INFO)  echo "${fg[blue]}[INFO]${reset_color} $message" ;;
        WARN)  echo "${fg[yellow]}[WARN]${reset_color} $message" ;;
        ERROR) echo "${fg[red]}[ERROR]${reset_color} $message" ;;
        SUCCESS) echo "${fg[green]}[SUCCESS]${reset_color} $message" ;;
    esac
    
    # File output
    if [[ -n "$WINLAB_CURRENT_LOG" ]]; then
        echo "[$timestamp] [$level] $message" >> "$WINLAB_CURRENT_LOG"
    fi
}

function log_info() { write_log "INFO" "$1" }
function log_warn() { write_log "WARN" "$1" }
function log_error() { write_log "ERROR" "$1" }
function log_success() { write_log "SUCCESS" "$1" }

# Initialize logging
setup_logging
```

---

## 🐍 Python Integration

### utm_interface.py
```python
#!/usr/bin/env python3
"""
UTM Interface for Windows Home Lab on macOS
Provides Python interface to UTM virtualization
"""

import subprocess
import json
import plistlib
import os
from pathlib import Path
from typing import Dict, List, Optional, Any

class UTMManager:
    """Manage UTM virtual machines programmatically"""
    
    def __init__(self):
        self.utm_app_path = "/Applications/UTM.app"
        self.utm_cli = os.path.expanduser("~/Library/Application Support/com.utmapp.UTM/utmctl")
        self.vm_config_dir = Path.home() / "Library" / "Application Support" / "com.utmapp.UTM" / "VMs"
        
    def is_utm_available(self) -> bool:
        """Check if UTM is installed and accessible"""
        return os.path.exists(self.utm_app_path)
    
    def list_vms(self) -> List[Dict[str, Any]]:
        """List all UTM VMs"""
        try:
            if os.path.exists(self.utm_cli):
                result = subprocess.run([self.utm_cli, "list", "--format", "json"], 
                                      capture_output=True, text=True, check=True)
                return json.loads(result.stdout)
            else:
                # Fallback to parsing VM directory
                vms = []
                if self.vm_config_dir.exists():
                    for vm_path in self.vm_config_dir.glob("*.utm"):
                        config_file = vm_path / "config.plist"
                        if config_file.exists():
                            with open(config_file, 'rb') as f:
                                config = plistlib.load(f)
                                vms.append({
                                    'name': config.get('Name', vm_path.stem),
                                    'path': str(vm_path),
                                    'running': self._is_vm_running(vm_path.name)
                                })
                return vms
        except Exception as e:
            print(f"Error listing VMs: {e}")
            return []
    
    def _is_vm_running(self, vm_name: str) -> bool:
        """Check if VM is currently running"""
        try:
            if os.path.exists(self.utm_cli):
                result = subprocess.run([self.utm_cli, "show", vm_name, "--format", "json"], 
                                      capture_output=True, text=True)
                if result.returncode == 0:
                    vm_info = json.loads(result.stdout)
                    return vm_info.get('state') == 'started'
            return False
        except:
            return False
    
    def create_vm_from_template(self, template_name: str, vm_name: str, 
                               memory: int = 8192, cpus: int = 4, 
                               disk_size: int = 80) -> Optional[str]:
        """Create VM from template"""
        try:
            # Create VM configuration
            vm_config = {
                "Name": vm_name,
                "Architecture": self._get_architecture(),
                "Machine": "q35",
                "CPU": {
                    "Count": cpus,
                    "Type": "host"
                },
                "Memory": {
                    "Size": memory
                },
                "Drives": [
                    {
                        "ImageName": f"{vm_name}.qcow2",
                        "ImageType": "disk",
                        "Interface": "virtio",
                        "Size": disk_size * 1024 * 1024 * 1024  # Convert GB to bytes
                    }
                ],
                "Network": [
                    {
                        "Interface": "virtio",
                        "Mode": "shared"
                    }
                ],
                "QEMU": {
                    "Arguments": []
                }
            }
            
            # Create VM directory and config
            vm_dir = self.vm_config_dir / f"{vm_name}.utm"
            vm_dir.mkdir(exist_ok=True)
            
            config_file = vm_dir / "config.plist"
            with open(config_file, 'wb') as f:
                plistlib.dump(vm_config, f)
            
            # Create disk image
            disk_path = vm_dir / f"{vm_name}.qcow2"
            subprocess.run([
                "qemu-img", "create", "-f", "qcow2", 
                str(disk_path), f"{disk_size}G"
            ], check=True)
            
            log_success(f"VM '{vm_name}' created successfully")
            return str(vm_dir)
            
        except Exception as e:
            log_error(f"Failed to create VM: {e}")
            return None
    
    def _get_architecture(self) -> str:
        """Get system architecture for UTM"""
        import platform
        arch = platform.machine().lower()
        return "aarch64" if arch in ("arm64", "aarch64") else "x86_64"
    
    def start_vm(self, vm_name: str) -> bool:
        """Start a VM"""
        try:
            if os.path.exists(self.utm_cli):
                subprocess.run([self.utm_cli, "start", vm_name], check=True)
                log_success(f"VM '{vm_name}' started")
                return True
            else:
                # Fallback to opening UTM app
                subprocess.run(["open", "-a", "UTM", vm_name], check=True)
                return True
        except Exception as e:
            log_error(f"Failed to start VM '{vm_name}': {e}")
            return False
    
    def stop_vm(self, vm_name: str) -> bool:
        """Stop a VM"""
        try:
            if os.path.exists(self.utm_cli):
                subprocess.run([self.utm_cli, "stop", vm_name], check=True)
                log_success(f"VM '{vm_name}' stopped")
                return True
            return False
        except Exception as e:
            log_error(f"Failed to stop VM '{vm_name}': {e}")
            return False
    
    def delete_vm(self, vm_name: str) -> bool:
        """Delete a VM"""
        try:
            vm_dir = self.vm_config_dir / f"{vm_name}.utm"
            if vm_dir.exists():
                # Stop VM first if running
                if self._is_vm_running(vm_name):
                    self.stop_vm(vm_name)
                
                # Delete VM directory
                import shutil
                shutil.rmtree(vm_dir)
                log_success(f"VM '{vm_name}' deleted")
                return True
            else:
                log_error(f"VM '{vm_name}' not found")
                return False
        except Exception as e:
            log_error(f"Failed to delete VM '{vm_name}': {e}")
            return False

# Logging functions for Python
def log_info(message): print(f"\033[0;34m[INFO]\033[0m {message}")
def log_warn(message): print(f"\033[1;33m[WARN]\033[0m {message}")
def log_error(message): print(f"\033[0;31m[ERROR]\033[0m {message}")
def log_success(message): print(f"\033[0;32m[SUCCESS]\033[0m {message}")
```

---

## 🚀 VM Creation Scripts

### create-win11-vm.zsh
```zsh
#!/bin/zsh
# Create Windows 11 VM on macOS using UTM

SCRIPT_DIR="$(cd "$(dirname "${0}")" && pwd)"
source "$SCRIPT_DIR/../common/validation.zsh"
source "$SCRIPT_DIR/../common/logging.zsh"
source "$SCRIPT_DIR/../../config/paths-config.zsh"

# Parse arguments
CUSTOM_NAME=""
MEMORY=8192
CPUS=4
DISK_SIZE=80

while [[ $# -gt 0 ]]; do
    case $1 in
        --name)
            CUSTOM_NAME="$2"
            shift 2
            ;;
        --memory)
            MEMORY="$2"
            shift 2
            ;;
        --cpus)
            CPUS="$2"
            shift 2
            ;;
        --disk)
            DISK_SIZE="$2"
            shift 2
            ;;
        -h|--help)
            echo "Windows 11 VM Creator for macOS"
            echo "Usage: $0 [--name CUSTOM_NAME] [--memory GB] [--cpus NUM] [--disk GB]"
            echo "  --name    Custom VM name (default: auto-generated)"
            echo "  --memory  Memory in GB (default: 8)"
            echo "  --cpus    CPU cores (default: 4)"
            echo "  --disk    Disk size in GB (default: 80)"
            exit 0
            ;;
        *)
            log_error "Unknown option: $1"
            exit 1
            ;;
    esac
done

# Validate environment
if ! validate_macos_environment; then
    exit 1
fi

# Check Python dependencies
if ! command -v python3 &> /dev/null; then
    log_error "Python 3 is required but not installed"
    log_info "Install with: brew install python3"
    exit 1
fi

# Generate VM name
if [[ -n "$CUSTOM_NAME" ]]; then
    vm_name="$CUSTOM_NAME"
else
    timestamp=$(date +"%H-%M-%S")
    vm_name="${WINLAB_CONFIG[CLIENT_PREFIX]}-$timestamp"
fi

log_info "Creating Windows 11 VM: $vm_name"

# Check if VM already exists
python3 -c "
import sys
sys.path.append('$SCRIPT_DIR/../python')
from winlab.utm_interface import UTMManager

utm = UTMManager()
existing_vms = [vm['name'] for vm in utm.list_vms()]
if '$vm_name' in existing_vms:
    print(f'VM {vm_name} already exists')
    exit(1)
" || {
    log_error "VM '$vm_name' already exists"
    exit 1
}

# Validate base image
base_image="$WINLAB_CONFIG[BASE_IMAGES_DIR]/$WINLAB_CONFIG[WIN11_BASE_IMAGE]"
if [[ ! -f "$base_image" ]]; then
    log_error "Base image not found: $base_image"
    log_info "Please run create-win11-base.zsh first"
    exit 1
fi

# Create VM using Python interface
python3 -c "
import sys
import os
sys.path.append('$SCRIPT_DIR/../python')
from winlab.utm_interface import UTMManager

utm = UTMManager()

# Check if base image exists for copying
base_image = '$base_image'
if not os.path.exists(base_image):
    print(f'Base image not found: {base_image}')
    exit(1)

# Create VM with base image
vm_dir = utm.create_vm_from_template(
    'win11-base', 
    '$vm_name',
    memory=$MEMORY,
    cpus=$CPUS,
    disk_size=$DISK_SIZE
)

if vm_dir:
    # Copy base image to new VM
    import shutil
    vm_disk = os.path.join(vm_dir, '$vm_name.qcow2')
    shutil.copy2(base_image, vm_disk)
    print(f'VM created at: {vm_dir}')
else:
    exit(1)
" || {
    log_error "Failed to create VM '$vm_name'"
    exit 1
}

log_success "VM '$vm_name' created successfully"

# Ask if user wants to start the VM
echo -n "Start the VM now? (y/N): "
read -r response
if [[ $response =~ ^[Yy]$ ]]; then
    python3 -c "
import sys
sys.path.append('$SCRIPT_DIR/../python')
from winlab.utm_interface import UTMManager

utm = UTMManager()
if utm.start_vm('$vm_name'):
    print('VM started successfully')
    # Open UTM application
    import subprocess
    subprocess.run(['open', '-a', 'UTM'])
else:
    exit(1)
" || {
        log_error "Failed to start VM '$vm_name'"
        exit 1
    }
    
    log_success "VM '$vm_name' started and UTM opened"
fi
```

---

## 📁 Configuration

### paths-config.zsh
```zsh
#!/bin/zsh
# Windows Home Lab Configuration for macOS

# Auto-detect architecture
ARCH=$(uname -m)
if [[ $ARCH == "arm64" ]]; then
    QEMU_ARCH="aarch64"
    VIRTIO_ARCH="aarch64"
else
    QEMU_ARCH="x86_64"
    VIRTIO_ARCH="x86_64"
fi

# Configuration associative array
typeset -A WINLAB_CONFIG

WINLAB_CONFIG=(
    # Directories
    BASE_DIR="$HOME/Library/Application Support/WinLab"
    BASE_IMAGES_DIR="$HOME/Library/Application Support/WinLab/BaseImages"
    VM_DIR="$HOME/Library/Application Support/WinLab/VMs"
    ISO_DIR="$HOME/Library/Application Support/WinLab/ISOs"
    LOG_DIR="$HOME/Library/Logs/WinLab"
    
    # VM Settings
    DEFAULT_MEMORY=8192  # MB
    DEFAULT_CPUS=4
    DEFAULT_DISK_SIZE=80  # GB
    
    # Architecture
    SYSTEM_ARCH="$ARCH"
    QEMU_ARCH="$QEMU_ARCH"
    
    # VM Naming
    CLIENT_PREFIX="Win11"
    SERVER_PREFIX="WinSrv"
    
    # ISO Files
    WIN11_ISO="26100.1742.240906-0331.ge_release_svc_refresh_CLIENTENTERPRISEEVAL_OEMRET_x64FRE_en-us.iso"
    WIN_SERVER_ISO="INSERT_SERVER_ISO_NAME"
    VIRTIO_ISO="virtio-win.iso"
    
    # Download URLs
    WIN11_DOWNLOAD_URL="https://go.microsoft.com/fwlink/?linkid=2289031&clcid=0x409&culture=en-us&country=us"
    WIN_SERVER_DOWNLOAD_URL="https://go.microsoft.com/fwlink/?linkid=2293312&clcid=0x409&culture=en-us&country=us"
    VIRTIO_DOWNLOAD_URL="https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/archive-virtio/virtio-win-0.1.271-1/virtio-win.iso"
    
    # Base Images
    WIN11_BASE_IMAGE="win11-base.qcow2"
    WIN_SERVER_BASE_IMAGE="win-server-base.qcow2"
    
    # UTM Settings
    UTM_VM_DIR="$HOME/Library/Application Support/com.utmapp.UTM/VMs"
    UTM_CONFIG_TEMPLATE="win11-template"
    
    # Performance
    ENABLE_CPU_PASSTHROUGH=true
    ENABLE_VIRTIO=true
    ENABLE_SPICE=false  # Not available on UTM
    ENABLE_TPM=true
    
    # Security
    ENABLE_ISOLATION=true
    DEFAULT_NETWORK_MODE="shared"
)

# Create directories if they don't exist
for dir_key in BASE_DIR BASE_IMAGES_DIR VM_DIR ISO_DIR LOG_DIR; do
    if [[ ! -d "${WINLAB_CONFIG[$dir_key]}" ]]; then
        mkdir -p "${WINLAB_CONFIG[$dir_key]}"
    fi
done

# Export for use in other scripts
export WINLAB_CONFIG
export WINLAB_SCRIPT_DIR="$(cd "$(dirname "${(%):-%x}")" && pwd)"
```

---

## 📦 Installation Script

### install-dependencies.zsh
```zsh
#!/bin/zsh
# Install Windows Home Lab dependencies on macOS

autoload colors; colors

function banner() {
    echo "${fg[cyan]}"
    echo "╔══════════════════════════════════════════════════════════════╗"
    echo "║                Windows Home Lab for macOS                    ║"
    echo "║                    Dependency Installer                      ║"
    echo "╚══════════════════════════════════════════════════════════════╝"
    echo "${reset_color}"
}

function check_root() {
    if [[ $EUID -eq 0 ]]; then
        log_error "Do not run this script as root"
        log_info "Run as regular user - sudo will be used when needed"
        exit 1
    fi
}

function install_homebrew() {
    if ! command -v brew &> /dev/null; then
        log_info "Installing Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        
        # Add Homebrew to PATH
        if [[ -x "/opt/homebrew/bin/brew" ]]; then
            echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zshrc
            eval "$(/opt/homebrew/bin/brew shellenv)"
        fi
    else
        log_success "Homebrew already installed"
    fi
}

function install_utm() {
    if [[ ! -d "/Applications/UTM.app" ]]; then
        log_info "Installing UTM..."
        brew install --cask utm
        log_success "UTM installed"
    else
        log_success "UTM already installed"
    fi
}

function install_qemu() {
    if ! command -v qemu-img &> /dev/null; then
        log_info "Installing QEMU..."
        brew install qemu
        log_success "QEMU installed"
    else
        log_success "QEMU already installed"
    fi
}

function install_python() {
    if ! command -v python3 &> /dev/null; then
        log_info "Installing Python 3..."
        brew install python3
        log_success "Python 3 installed"
    else
        log_success "Python 3 already installed"
    fi
}

function install_python_deps() {
    log_info "Installing Python dependencies..."
    
    # Create virtual environment if it doesn't exist
    if [[ ! -d "$HOME/.winlab-venv" ]]; then
        python3 -m venv "$HOME/.winlab-venv"
    fi
    
    # Activate virtual environment and install packages
    source "$HOME/.winlab-venv/bin/activate"
    
    # Create requirements file
    cat > /tmp/winlab-requirements.txt << EOF
requests>=2.28.0
plistlib>=0.1
psutil>=5.9.0
EOF
    
    pip3 install -r /tmp/winlab-requirements.txt
    
    log_success "Python dependencies installed"
}

function setup_xcode_tools() {
    if ! xcode-select -p &> /dev/null; then
        log_info "Installing Xcode Command Line Tools..."
        xcode-select --install
        
        log_info "Waiting for Xcode tools installation..."
        while ! xcode-select -p &> /dev/null; do
            sleep 5
        done
        
        log_success "Xcode Command Line Tools installed"
    else
        log_success "Xcode Command Line Tools already installed"
    fi
}

function configure_permissions() {
    log_info "Configuring permissions..."
    
    # Ensure proper permissions for WinLab directories
    for dir in "$HOME/Library/Application Support/WinLab" "$HOME/Library/Logs/WinLab"; do
        if [[ -d "$dir" ]]; then
            chmod 755 "$dir"
            chown "$(whoami):staff" "$dir"
        fi
    done
    
    log_success "Permissions configured"
}

# Main installation
banner
check_root

log_info "Starting Windows Home Lab dependency installation..."

setup_xcode_tools
install_homebrew
install_qemu
install_utm
install_python
install_python_deps
configure_permissions

echo ""
log_success "Installation completed successfully!"
echo ""
log_info "Next steps:"
echo "1. Run: ./setup-winlab.zsh"
echo "2. Download required ISOs"
echo "3. Create base images"
echo "4. Start creating VMs!"
echo ""
log_info "For help, run: ./scripts/utilities/help.zsh"
```

---

## 🌐 Web Interface

### web_interface.py
```python
#!/usr/bin/env python3
"""
Web Interface for Windows Home Lab on macOS
Provides browser-based VM management
"""

from flask import Flask, render_template, request, jsonify
import sys
import os
from pathlib import Path

# Add local modules
sys.path.append(str(Path(__file__).parent.parent))
from winlab.utm_interface import UTMManager
from winlab.config import WinLabConfig

app = Flask(__name__)
utm = UTMManager()
config = WinLabConfig()

@app.route('/')
def dashboard():
    """Main dashboard showing all VMs"""
    vms = utm.list_vms()
    return render_template('dashboard.html', vms=vms, config=config)

@app.route('/api/vms')
def api_vms():
    """API endpoint to get VM list"""
    vms = utm.list_vms()
    return jsonify(vms)

@app.route('/api/vm/<vm_name>/start', methods=['POST'])
def start_vm(vm_name):
    """Start a VM"""
    success = utm.start_vm(vm_name)
    return jsonify({'success': success})

@app.route('/api/vm/<vm_name>/stop', methods=['POST'])
def stop_vm(vm_name):
    """Stop a VM"""
    success = utm.stop_vm(vm_name)
    return jsonify({'success': success})

@app.route('/api/vm/<vm_name>/delete', methods=['DELETE'])
def delete_vm(vm_name):
    """Delete a VM"""
    success = utm.delete_vm(vm_name)
    return jsonify({'success': success})

@app.route('/api/vm/create', methods=['POST'])
def create_vm():
    """Create a new VM"""
    data = request.json
    vm_name = data.get('name')
    memory = data.get('memory', 8192)
    cpus = data.get('cpus', 4)
    disk_size = data.get('disk_size', 80)
    
    vm_dir = utm.create_vm_from_template(
        'win11-base', vm_name, memory, cpus, disk_size
    )
    
    success = vm_dir is not None
    return jsonify({'success': success, 'vm_dir': vm_dir})

if __name__ == '__main__':
    # Create templates directory
    template_dir = Path(__file__).parent / 'templates'
    template_dir.mkdir(exist_ok=True)
    
    # Simple HTML template
    dashboard_html = '''
<!DOCTYPE html>
<html>
<head>
    <title>Windows Home Lab - Dashboard</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; }
        .vm-card { border: 1px solid #ccc; margin: 10px 0; padding: 15px; border-radius: 5px; }
        .vm-running { background-color: #d4edda; }
        .vm-stopped { background-color: #f8d7da; }
        button { margin: 5px; padding: 8px 15px; }
        .create-form { border: 1px solid #ddd; padding: 20px; margin: 20px 0; }
    </style>
</head>
<body>
    <h1>Windows Home Lab Dashboard</h1>
    
    <div class="create-form">
        <h2>Create New VM</h2>
        <form id="createVmForm">
            <input type="text" id="vmName" placeholder="VM Name" required>
            <input type="number" id="memory" placeholder="Memory (MB)" value="8192">
            <input type="number" id="cpus" placeholder="CPUs" value="4">
            <input type="number" id="diskSize" placeholder="Disk Size (GB)" value="80">
            <button type="submit">Create VM</button>
        </form>
    </div>
    
    <div id="vmList">
        {% for vm in vms %}
        <div class="vm-card {% if vm.running %}vm-running{% else %}vm-stopped{% endif %}">
            <h3>{{ vm.name }}</h3>
            <p>Status: {% if vm.running %}Running{% else %}Stopped{% endif %}</p>
            <p>Path: {{ vm.path }}</p>
            {% if vm.running %}
            <button onclick="stopVm('{{ vm.name }}')">Stop</button>
            {% else %}
            <button onclick="startVm('{{ vm.name }}')">Start</button>
            {% endif %}
            <button onclick="deleteVm('{{ vm.name }}')">Delete</button>
        </div>
        {% endfor %}
    </div>
    
    <script>
        function startVm(name) {
            fetch(`/api/vm/${name}/start`, {method: 'POST'})
                .then(response => response.json())
                .then(data => location.reload());
        }
        
        function stopVm(name) {
            fetch(`/api/vm/${name}/stop`, {method: 'POST'})
                .then(response => response.json())
                .then(data => location.reload());
        }
        
        function deleteVm(name) {
            if (confirm('Delete VM ' + name + '?')) {
                fetch(`/api/vm/${name}`, {method: 'DELETE'})
                    .then(response => response.json())
                    .then(data => location.reload());
            }
        }
        
        document.getElementById('createVmForm').onsubmit = function(e) {
            e.preventDefault();
            const data = {
                name: document.getElementById('vmName').value,
                memory: parseInt(document.getElementById('memory').value),
                cpus: parseInt(document.getElementById('cpus').value),
                disk_size: parseInt(document.getElementById('diskSize').value)
            };
            
            fetch('/api/vm/create', {
                method: 'POST',
                headers: {'Content-Type': 'application/json'},
                body: JSON.stringify(data)
            }).then(response => response.json())
              .then(data => location.reload());
        };
        
        // Auto-refresh every 30 seconds
        setTimeout(() => location.reload(), 30000);
    </script>
</body>
</html>
    '''
    
    with open(template_dir / 'dashboard.html', 'w') as f:
        f.write(dashboard_html)
    
    app.run(host='127.0.0.1', port=5000, debug=True)
```

---

## 🚀 Quick Start Guide

### One-line Installation
```zsh
# Install Windows Home Lab on macOS
/bin/zsh -c "$(curl -fsSL https://raw.githubusercontent.com/E7H31234L/Windows-Home-Lab/main/macos-host/install/install-dependencies.zsh)"
```

### Manual Setup
```zsh
# 1. Clone repository
git clone https://github.com/E7H31234L/Windows-Home-Lab.git
cd Windows-Home-Lab/macos-host

# 2. Install dependencies
./install/install-dependencies.zsh

# 3. Setup configuration
./install/setup-winlab.zsh

# 4. Download ISOs
./scripts/utilities/download-isos.zsh

# 5. Create base image
./scripts/create-base/create-win11-base.zsh

# 6. Create VM
./scripts/create-vm/create-win11-vm.zsh --name "Test-Win11"
```

---

## 🎯 Benefits Over Linux Version

1. **Native Apple Silicon Support** - Optimized for M1/M2/M3 chips
2. **Better User Experience** - macOS-native interface and integration
3. **UTM Integration** - Modern QEMU frontend with excellent macOS integration
4. **Touch ID Support** - Secure authentication for VM operations
5. **iCloud Integration** - Store VM configurations and snapshots in iCloud

---

## 🔄 Migration Options

### From Linux
1. **Export base images** from Linux as QCOW2
2. **Import to macOS** using UTM import function
3. **Convert to UTM format** automatically during import
4. **Update configuration** for macOS paths

### From Parallels/VMware
1. **Export VM** as OVF/OVA format
2. **Import to UTM** using conversion tools
3. **Install VirtIO drivers** for better performance
4. **Optimize for Apple Silicon** if applicable

This implementation provides a robust, macOS-native solution while maintaining feature parity with the existing Linux version.