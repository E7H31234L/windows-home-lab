#!/bin/bash
##################################################################
# Install Dependencies and Setup Environment
# Author: Windows Home Lab Project
# Version: 1.0
# Description: Installs required dependencies and configures environment
# Usage: ./install.sh [--platform PLATFORM]
##################################################################

set -euo pipefail

# Import platform detection
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../common/platform-detection.sh"

# Parse arguments
PLATFORM_OVERRIDE=""
while [[ $# -gt 0 ]]; do
    case $1 in
        --platform)
            PLATFORM_OVERRIDE="$2"
            shift 2
            ;;
        --help|-h)
            echo "Windows Home Lab - Dependency Installation"
            echo "Usage: $0 [--platform PLATFORM]"
            echo "  --platform PLATFORM  Override platform detection (linux/windows/macos)"
            echo "  --help             Show this help message"
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            exit 1
            ;;
    esac
done

# Detect platform
if [[ -n "$PLATFORM_OVERRIDE" ]]; then
    PLATFORM="$PLATFORM_OVERRIDE"
else
    detect_platform
fi

echo "Installing dependencies for platform: $PLATFORM"

# Platform-specific installation
case "$PLATFORM" in
    "linux")
        install_linux_dependencies
        ;;
    "windows")
        install_windows_dependencies
        ;;
    "macos")
        install_macos_dependencies
        ;;
    *)
        echo "Unsupported platform: $PLATFORM"
        exit 1
        ;;
esac

# Verify installation
verify_installation

echo "Installation completed successfully!"

##################################################################
# Platform-specific Installation Functions
##################################################################

install_linux_dependencies() {
    echo "Installing Linux dependencies..."
    
    # Detect distribution
    detect_linux_distribution
    
    # Update package cache
    case "$PACKAGE_MANAGER" in
        "apt")
            sudo apt update
            sudo apt install -y \
                qemu-kvm \
                libvirt-daemon-system \
                virtinst \
                ovmf \
                virt-manager \
                spice-vdagent \
                spice-webdavd \
                aria2 \
                libvirt-clients \
                qemu-utils \
                bridge-utils \
                ebtables \
                dnsmasq-base
            ;;
        "yum"|"dnf")
            sudo "$PACKAGE_MANAGER" update -y
            sudo "$PACKAGE_MANAGER" install -y \
                qemu-kvm \
                libvirt-daemon \
                virt-install \
                edk2-ovmf \
                virt-manager \
                spice-vdagent \
                aria2 \
                libvirt-client \
                qemu-img \
                bridge-utils
            ;;
        *)
            echo "Unsupported Linux package manager: $PACKAGE_MANAGER"
            echo "Please install dependencies manually"
            exit 1
            ;;
    esac
    
    # Configure user groups
    configure_linux_groups
    
    # Start and enable services
    configure_linux_services
}

install_windows_dependencies() {
    echo "Installing Windows dependencies..."
    echo "Note: Some dependencies may require manual installation"
    
    if command -v winget &> /dev/null; then
        echo "Using winget to install dependencies..."
        
        # Install Chocolatey if not present
        if ! command -v choco &> /dev/null; then
            echo "Installing Chocolatey..."
            winget install Chocolatey.Chocolatey
        fi
        
        # Install dependencies via Chocolatey
        choco install -y virtio qemu-vm
    else
        echo "winget not found. Please install manually:"
        echo "1. Enable Hyper-V in Windows Features"
        echo "2. Enable WSL2"
        echo "3. Install QEMU for Windows"
        echo "4. Install VirtIO drivers"
    fi
}

install_macos_dependencies() {
    echo "Installing macOS dependencies..."
    
    # Install Homebrew if not present
    if ! command -v brew &> /dev/null; then
        echo "Installing Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    fi
    
    # Install UTM for virtualization
    if ! command -v utm &> /dev/null; then
        echo "Installing UTM..."
        brew install --cask utm
    fi
    
    # Install QEMU for command-line operations
    brew install qemu
    
    echo "For full functionality, consider:"
    echo "1. Installing UTM for GUI VM management"
    echo "2. Setting up UTM command-line tools"
}

##################################################################
# Configuration Functions
##################################################################

configure_linux_groups() {
    echo "Configuring user groups..."
    
    local groups_to_add="kvm,libvirt"
    IFS=',' read -ra groups_array <<< "$groups_to_add"
    
    for group in "${groups_array[@]}"; do
        if ! groups | grep -q "\b${group}\b"; then
            echo "Adding user to $group group..."
            sudo usermod -aG "$group" "$USER"
            echo "You may need to log out and log back in for group changes to take effect"
        else
            echo "Already in group: $group"
        fi
    done
}

configure_linux_services() {
    echo "Configuring libvirt services..."
    
    # Start and enable libvirt daemon
    sudo systemctl start libvirtd
    sudo systemctl enable libvirtd
    
    # Start and enable virtlogd
    sudo systemctl start virtlogd
    sudo systemctl enable virtlogd
    
    # Configure default network
    if sudo virsh net-list --all | grep -q "default"; then
        if ! sudo virsh net-list | grep -q "default"; then
            echo "Starting default libvirt network..."
            sudo virsh net-start default
            sudo virsh net-autostart default
        fi
    fi
    
    echo "Services configured successfully"
}

##################################################################
# Verification Functions
##################################################################

verify_installation() {
    echo "Verifying installation..."
    
    case "$PLATFORM" in
        "linux")
            verify_linux_installation
            ;;
        "windows")
            verify_windows_installation
            ;;
        "macos")
            verify_macos_installation
            ;;
    esac
}

verify_linux_installation() {
    local errors=0
    
    # Check critical commands
    local commands=("qemu-system-x86_64" "virsh" "virt-install" "qemu-img")
    for cmd in "${commands[@]}"; do
        if command -v "$cmd" &> /dev/null; then
            echo "✓ $cmd is available"
        else
            echo "✗ $cmd is missing"
            ((errors++))
        fi
    done
    
    # Check KVM support
    if [[ -e /dev/kvm ]]; then
        echo "✓ KVM device is available"
    else
        echo "✗ KVM device not found"
        ((errors++))
    fi
    
    # Check libvirtd service
    if systemctl is-active --quiet libvirtd; then
        echo "✓ libvirtd service is running"
    else
        echo "✗ libvirtd service is not running"
        ((errors++))
    fi
    
    if [[ $errors -gt 0 ]]; then
        echo "Verification failed with $errors errors"
        exit 1
    else
        echo "✓ All checks passed"
    fi
}

verify_windows_installation() {
    echo "Windows verification requires manual confirmation"
    echo "Please ensure:"
    echo "1. Hyper-V is enabled in Windows Features"
    echo "2. WSL2 is installed and working"
    echo "3. QEMU is installed and accessible"
}

verify_macos_installation() {
    local errors=0
    
    if command -v brew &> /dev/null; then
        echo "✓ Homebrew is available"
    else
        echo "✗ Homebrew is missing"
        ((errors++))
    fi
    
    if command -v qemu-system-x86_64 &> /dev/null; then
        echo "✓ QEMU is available"
    else
        echo "✗ QEMU is missing"
        ((errors++))
    fi
    
    if [[ $errors -eq 0 ]]; then
        echo "✓ macOS verification passed"
    else
        echo "✗ macOS verification failed"
        exit 1
    fi
}

exit 0