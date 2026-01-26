#!/bin/bash
# Dynamic configuration loader for Windows Home Lab

# Import logging functions if not already available
if declare -f log_info >/dev/null; then
    true
else
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    BLUE='\033[0;34m'
    NC='\033[0m'
    log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
    log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
    log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
    log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
fi

# Load platform-specific configuration
load_platform_config() {
    # Detect platform if not already detected
    if [[ -z "$PLATFORM" ]]; then
        if [[ -f "$(dirname "${BASH_SOURCE[0]}")/platform-detection.sh" ]]; then
            source "$(dirname "${BASH_SOURCE[0]}")/platform-detection.sh"
            detect_platform
        else
            log_error "Platform detection module not found"
            return 1
        fi
    fi
    
    # Load platform-specific configuration file
    local config_file="config/paths-${PLATFORM}.conf"
    
    if [[ -f "$config_file" ]]; then
        source "$config_file"
        log_success "Loaded ${PLATFORM}-specific configuration from $config_file"
    else
        log_warn "Configuration file not found: $config_file"
        log_info "Generating default configuration..."
        generate_default_config
    fi
    
    # Override with user configuration if exists
    load_user_config
    
    # Validate loaded configuration
    validate_config
    
    return 0
}

# Generate default configuration for unsupported platforms
generate_default_config() {
    log_info "Generating default configuration for $PLATFORM..."
    
    # Set reasonable defaults based on platform
    case "$PLATFORM" in
        "linux")
            # Linux defaults
            BASE_CONFIG_DIR="/etc/winlab"
            USER_CONFIG_DIR="$HOME/.config/winlab"
            LIBVIRT_BASE_DIR="/var/lib/libvirt/images/base"
            LIBVIRT_CHILD_DIR="/var/lib/libvirt/images"
            LIBVIRT_BOOT_DIR="/var/lib/libvirt/boot"
            DEFAULT_DOWNLOAD_DIR="$HOME/Downloads/ISOs"
            LOG_DIR="/var/log/winlab"
            
            # Linux-specific settings
            REQUIRED_GROUPS="kvm,libvirt"
            REQUIRED_SERVICES="libvirtd,virtlogd"
            DEFAULT_DEPS="qemu-kvm,libvirt-daemon-system,virtinst,ovmf,virt-manager,aria2c"
            ;;
        "windows")
            # Windows defaults
            BASE_CONFIG_DIR="${PROGRAMDATA:-C:\\ProgramData}\\WinLab"
            USER_CONFIG_DIR="${USERPROFILE:-C:\\Users\\$USERNAME}\\.winlab"
            LIBVIRT_BASE_DIR="${PROGRAMDATA:-C:\\ProgramData}\\WinLab\\BaseImages"
            LIBVIRT_CHILD_DIR="${PROGRAMDATA:-C:\\ProgramData}\\WinLab\\VMs"
            LIBVIRT_BOOT_DIR="${PROGRAMDATA:-C:\\ProgramData}\\WinLab\\ISOs"
            DEFAULT_DOWNLOAD_DIR="${USERPROFILE:-C:\\Users\\$USERNAME}\\Downloads\\ISOs}"
            LOG_DIR="${USERPROFILE:-C:\\Users\\$USERNAME}\\WinLabLogs"
            
            # Windows-specific settings
            REQUIRED_FEATURES="Microsoft-Hyper-V"
            REQUIRED_SERVICES="vmcompute,vmms"
            DEFAULT_DEPS="Microsoft.PowerShell,Microsoft.WindowsTerminal,7zip.7zip,Git.Git"
            ;;
        "macos")
            # macOS defaults
            BASE_CONFIG_DIR="/usr/local/etc/winlab"
            USER_CONFIG_DIR="$HOME/Library/Application Support/WinLab"
            LIBVIRT_BASE_DIR="$HOME/Library/Application Support/WinLab/BaseImages"
            LIBVIRT_CHILD_DIR="$HOME/Library/Application Support/WinLab/VMs"
            LIBVIRT_BOOT_DIR="$HOME/Library/Application Support/WinLab/ISOs"
            DEFAULT_DOWNLOAD_DIR="$HOME/Downloads/ISOs"
            LOG_DIR="$HOME/Library/Logs/WinLab"
            
            # macOS-specific settings
            REQUIRED_FEATURES="VirtualizationFramework"
            REQUIRED_SERVICES="com.utmapp.UTM"
            DEFAULT_DEPS="utm,qemu,brew,python3"
            ;;
        *)
            log_error "Unsupported platform: $PLATFORM"
            return 1
            ;;
    esac
    
    # Common settings for all platforms
    CLIENT_PREFIX="Win11"
    SERVER_PREFIX="WinSrv"
    DEFAULT_MEMORY="8192"
    DEFAULT_VCPUS="4"
    DEFAULT_NETWORK="default"
    DEFAULT_MACHINE="q35"
    DEFAULT_BOOT="uefi"
    
    # ISO settings (will be updated dynamically)
    WIN11_ISO_NAME=""
    WINSRV_ISO_NAME=""
    VIRTIO_ISO_NAME="virtio-win.iso"
    
    log_success "Generated default configuration for $PLATFORM"
}

# Load user configuration overrides
load_user_config() {
    local user_config="$USER_CONFIG_DIR/paths.conf"
    
    if [[ -f "$user_config" ]]; then
        source "$user_config"
        log_info "Loaded user configuration overrides from $user_config"
    else
        log_info "No user configuration found at $user_config"
        
        # Create user config directory and example config
        create_user_config_template
    fi
}

# Create user configuration template
create_user_config_template() {
    if [[ ! -d "$USER_CONFIG_DIR" ]]; then
        mkdir -p "$USER_CONFIG_DIR"
        log_info "Created user config directory: $USER_CONFIG_DIR"
    fi
    
    local user_config="$USER_CONFIG_DIR/paths.conf"
    
    if [[ ! -f "$user_config" ]]; then
        cat > "$user_config" << EOF
# Windows Home Lab User Configuration
# Override default settings here

# VM Settings
DEFAULT_MEMORY="8192"      # RAM in KB
DEFAULT_VCPUS="4"          # CPU cores
DEFAULT_NETWORK="default"    # Network name
DEFAULT_MACHINE="q35"        # Machine type

# Custom Paths (uncomment to override)
# DEFAULT_DOWNLOAD_DIR="$HOME/Downloads/MyISOs"
# LOG_DIR="$HOME/.winlab/logs"

# VM Naming
CLIENT_PREFIX="Win11"
SERVER_PREFIX="WinSrv"

# Performance Settings
# ENABLE_CPU_PASSTHROUGH="true"
# ENABLE_VIRTIO="true"
# ENABLE_TPM="true"
EOF
        log_info "Created user configuration template: $user_config"
        log_info "Edit this file to customize your WinLab settings"
    fi
}

# Validate loaded configuration
validate_config() {
    log_info "Validating configuration..."
    
    local errors=0
    
    # Validate essential directories
    local dirs=("$LIBVIRT_BASE_DIR" "$LIBVIRT_CHILD_DIR" "$LIBVIRT_BOOT_DIR" "$DEFAULT_DOWNLOAD_DIR")
    
    for dir in "${dirs[@]}"; do
        if [[ -z "$dir" ]]; then
            log_error "Required directory is not defined"
            ((errors++))
        fi
    done
    
    # Validate essential settings
    if [[ -z "$CLIENT_PREFIX" ]]; then
        log_error "CLIENT_PREFIX is not defined"
        ((errors++))
    fi
    
    if [[ -z "$SERVER_PREFIX" ]]; then
        log_error "SERVER_PREFIX is not defined"
        ((errors++))
    fi
    
    if [[ -z "$DEFAULT_MEMORY" || "$DEFAULT_MEMORY" -lt 1024 ]]; then
        log_error "DEFAULT_MEMORY must be at least 1024 KB"
        ((errors++))
    fi
    
    if [[ -z "$DEFAULT_VCPUS" || "$DEFAULT_VCPUS" -lt 1 ]]; then
        log_error "DEFAULT_VCPUS must be at least 1"
        ((errors++))
    fi
    
    # Platform-specific validation
    validate_platform_config || ((errors++))
    
    if [[ $errors -gt 0 ]]; then
        log_error "Configuration validation failed with $errors errors"
        return 1
    else
        log_success "Configuration validation passed"
        return 0
    fi
}

# Platform-specific configuration validation
validate_platform_config() {
    case "$PLATFORM" in
        "linux")
            validate_linux_config
            ;;
        "windows")
            validate_windows_config
            ;;
        "macos")
            validate_macos_config
            ;;
        *)
            log_error "Cannot validate configuration for unknown platform: $PLATFORM"
            return 1
            ;;
    esac
}

validate_linux_config() {
    # Check for Linux-specific requirements
    if [[ ! -f /etc/os-release ]]; then
        log_error "Cannot determine Linux distribution"
        return 1
    fi
    
    if [[ ! -d /var/lib/libvirt ]]; then
        log_warn "Libvirt directory does not exist: /var/lib/libvirt"
        log_info "Will be created during setup"
    fi
    
    return 0
}

validate_windows_config() {
    # Check for Windows-specific requirements
    if [[ -z "$PROGRAMDATA" && -z "$PROGRAMDATA" ]]; then
        log_error "Cannot determine Windows ProgramData directory"
        return 1
    fi
    
    if [[ -z "$USERPROFILE" && -z "$USERPROFILE" ]]; then
        log_error "Cannot determine Windows user profile directory"
        return 1
    fi
    
    return 0
}

validate_macos_config() {
    # Check for macOS-specific requirements
    if [[ ! -d "$HOME/Library" ]]; then
        log_error "Cannot find macOS Library directory"
        return 1
    fi
    
    return 0
}

# Display current configuration
show_config() {
    echo ""
    echo "=== Windows Home Lab Configuration ==="
    echo "Platform: $PLATFORM ($DISTRO)"
    echo "Architecture: $ARCH"
    echo ""
    echo "Directories:"
    echo "  Base Config: ${BASE_CONFIG_DIR:-Not Set}"
    echo "  User Config: ${USER_CONFIG_DIR:-Not Set}"
    echo "  Base Images: ${LIBVIRT_BASE_DIR:-Not Set}"
    echo "  Child Images: ${LIBVIRT_CHILD_DIR:-Not Set}"
    echo "  Boot/ISOs: ${LIBVIRT_BOOT_DIR:-Not Set}"
    echo "  Downloads: ${DEFAULT_DOWNLOAD_DIR:-Not Set}"
    echo "  Logs: ${LOG_DIR:-Not Set}"
    echo ""
    echo "VM Settings:"
    echo "  Client Prefix: ${CLIENT_PREFIX:-Not Set}"
    echo "  Server Prefix: ${SERVER_PREFIX:-Not Set}"
    echo "  Default Memory: ${DEFAULT_MEMORY:-Not Set} KB"
    echo "  Default CPUs: ${DEFAULT_VCPUS:-Not Set}"
    echo "  Default Network: ${DEFAULT_NETWORK:-Not Set}"
    echo "  Default Machine: ${DEFAULT_MACHINE:-Not Set}"
    echo ""
    echo "Platform Requirements:"
    echo "  Required Groups: ${REQUIRED_GROUPS:-Not Set}"
    echo "  Required Services: ${REQUIRED_SERVICES:-Not Set}"
    echo "  Dependencies: ${DEFAULT_DEPS:-Not Set}"
    echo "================================"
}

# Export configuration variables
export_config() {
    # Export all configuration variables
    export PLATFORM ARCH DISTRO PACKAGE_MANAGER VIRT_BACKEND
    export BASE_CONFIG_DIR USER_CONFIG_DIR
    export LIBVIRT_BASE_DIR LIBVIRT_CHILD_DIR LIBVIRT_BOOT_DIR
    export DEFAULT_DOWNLOAD_DIR LOG_DIR
    export CLIENT_PREFIX SERVER_PREFIX
    export DEFAULT_MEMORY DEFAULT_VCPUS DEFAULT_NETWORK DEFAULT_MACHINE DEFAULT_BOOT
    export REQUIRED_GROUPS REQUIRED_SERVICES DEFAULT_DEPS REQUIRED_FEATURES
    export WIN11_ISO_NAME WINSRV_ISO_NAME VIRTIO_ISO_NAME
    
    log_info "Configuration variables exported"
}

# Auto-create required directories
ensure_directories() {
    local dirs=(
        "$BASE_CONFIG_DIR"
        "$USER_CONFIG_DIR"
        "$LIBVIRT_BASE_DIR"
        "$LIBVIRT_CHILD_DIR"
        "$LIBVIRT_BOOT_DIR"
        "$DEFAULT_DOWNLOAD_DIR"
        "$LOG_DIR"
    )
    
    for dir in "${dirs[@]}"; do
        if [[ ! -d "$dir" ]]; then
            log_info "Creating directory: $dir"
            mkdir -p "$dir"
        fi
    done
    
    log_success "Required directories created/verified"
}

# Export all functions for use in other scripts
export -f load_platform_config generate_default_config load_user_config
export -f create_user_config_template validate_config validate_platform_config
export -f validate_linux_config validate_windows_config validate_macos_config
export -f show_config export_config ensure_directories