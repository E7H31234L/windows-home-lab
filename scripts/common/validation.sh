#!/bin/bash
# Common validation and utility functions for Windows Home Lab

# Import platform detection and configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/platform-detection.sh"
source "$SCRIPT_DIR/config-loader.sh"
source "$SCRIPT_DIR/command-abstraction.sh"

# Initialize platform detection and configuration
detect_full_platform
load_platform_config
export_config

# Color codes for output (fallback if not defined elsewhere)
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Enhanced logging functions (will be overridden by command-abstraction if loaded)
if ! declare -f log_info >/dev/null; then
    log_info() {
        echo -e "${BLUE}[INFO]${NC} $1"
    }

    log_warn() {
        echo -e "${YELLOW}[WARN]${NC} $1"
    }

    log_error() {
        echo -e "${RED}[ERROR]${NC} $1"
    }

    log_success() {
        echo -e "${GREEN}[SUCCESS]${NC} $1"
    }
fi

# Validation functions
validate_base_image() {
    local base_path="$1"
    local base_name="$2"
    
    if [[ ! -f "$base_path" ]]; then
        log_error "Base image not found: $base_path"
        log_error "Please run create-$base_name-base.sh first"
        exit 1
    fi
    
    log_success "Base image validated: $base_name"
}

validate_sudo() {
    if [[ $EUID -eq 0 ]]; then
        log_error "Do not run this script as root directly"
        log_error "Run as regular user with sudo access"
        exit 1
    fi
    
    if ! sudo -n true 2>/dev/null; then
        log_error "Sudo access required but not available"
        exit 1
    fi
    
    log_success "Sudo access validated"
}

validate_command() {
    local cmd="$1"
    local package="${2:-$cmd}"
    
    if ! command -v "$cmd" &> /dev/null; then
        log_error "$cmd is required but not installed"
        log_info "Attempting to install: $package"
        install_package "$package"
        
        if [[ $? -eq 0 ]]; then
            log_success "$cmd is now available"
            return 0
        else
            log_error "Failed to install $cmd"
            log_info "Please install manually using your package manager"
            exit 1
        fi
    else
        log_success "$cmd validated"
        return 0
    fi
}

validate_directory() {
    local dir_path="$1"
    local dir_purpose="$2"
    
    if [[ ! -d "$dir_path" ]]; then
        log_warn "$dir_purpose directory not found: $dir_path"
        read -p "Create it? (y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            create_directory "$dir_path" || { log_error "Failed to create directory"; exit 1; }
            log_success "Created directory: $dir_path"
        else
            log_error "Required directory missing: $dir_path"
            exit 1
        fi
    else
        log_success "Directory exists: $dir_path"
    fi
}

validate_groups() {
    log_info "Validating required groups/privileges..."
    
    case "$PLATFORM" in
        "linux")
            validate_linux_groups
            ;;
        "windows")
            validate_windows_privileges
            ;;
        "macos")
            validate_macos_permissions
            ;;
        *)
            log_error "Group validation not implemented for: $PLATFORM"
            return 1
            ;;
    esac
    
    log_success "Groups/privileges validated"
    return 0
}

validate_linux_groups() {
    local groups_to_check="$REQUIRED_GROUPS"
    
    IFS=',' read -ra group_array <<< "$groups_to_check"
    
    for group in "${group_array[@]}"; do
        if ! groups | grep -q "\b${group}\b"; then
            log_error "User not in $group group"
            log_info "Adding to group: $group"
            sudo usermod -aG "$group" "$USER"
            
            if [[ $? -eq 0 ]]; then
                log_warn "You may need to log out and log back in for group changes to take effect"
            else
                log_error "Failed to add to group: $group"
                return 1
            fi
        else
            log_success "Already in group: $group"
        fi
    done
}

validate_windows_privileges() {
    log_info "Checking Windows privileges..."
    
    # Check if running as administrator
    if command -v PowerShell &> /dev/null; then
        local is_admin=$(PowerShell -Command "[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)")
        
        if [[ "$is_admin" =~ "True" ]]; then
            log_success "Running with administrator privileges"
        else
            log_error "Not running as administrator - some operations may fail"
            log_info "Please run PowerShell as Administrator"
            return 1
        fi
        
        # Check Hyper-V requirements
        local hyper_v_check=$(PowerShell -Command "Get-ComputerInfo | Select-Object HyperV*")
        if echo "$hyper_v_check" | grep -q "True"; then
            log_success "Hyper-V requirements satisfied"
        else
            log_error "Hyper-V requirements not met"
            log_info "Please enable Hyper-V in Windows Features"
            return 1
        fi
    else
        log_warn "PowerShell not available - cannot validate Windows privileges"
    fi
}

validate_macos_permissions() {
    log_info "Checking macOS permissions..."
    
    # Check virtualization support
    if [[ $(uname -m) == "arm64" ]]; then
        if sysctl -n hw.optional.arm64 2>/dev/null | grep -q "1"; then
            log_success "Apple Silicon virtualization support available"
        else
            log_error "Apple Silicon virtualization not available"
            return 1
        fi
    else
        if sysctl -n machdep.cpu.features 2>/dev/null | grep -q "VMX"; then
            log_success "Intel Mac virtualization support available"
        else
            log_error "Intel Mac virtualization not available - check BIOS settings"
            return 1
        fi
    fi
    
    # Check for required tools
    if ! command -v brew &> /dev/null; then
        log_error "Homebrew is required but not installed"
        log_info "Install from: https://brew.sh"
        return 1
    else
        log_success "Homebrew is available"
    fi
}

# VM utility functions
generate_vm_name() {
    local prefix="$1"
    local current_time=$(date +"%H-%M-%S")
    echo "${prefix}-${current_time}"
}

get_vm_status() {
    local vm_name="$1"
    virsh list --all | grep -q "$vm_name"
    case $? in
        0) echo "defined" ;;
        1) echo "not_found" ;;
        *) echo "error" ;;
    esac
}

cleanup_on_exit() {
    log_info "Cleaning up temporary files..."
    # Add any cleanup operations here
}

# Set up cleanup trap
trap cleanup_on_exit EXIT