#!/bin/bash
# Common validation and utility functions for Windows Home Lab

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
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
    local package="$2"
    
    if ! command -v "$cmd" &> /dev/null; then
        log_error "$cmd is required but not installed"
        log_info "Install with: sudo apt install $package"
        exit 1
    fi
    
    log_success "$cmd validated"
}

validate_directory() {
    local dir_path="$1"
    local dir_purpose="$2"
    
    if [[ ! -d "$dir_path" ]]; then
        log_warn "$dir_purpose directory not found: $dir_path"
        read -p "Create it? (y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            sudo mkdir -p "$dir_path" || { log_error "Failed to create directory"; exit 1; }
            log_success "Created directory: $dir_path"
        else
            log_error "Required directory missing: $dir_path"
            exit 1
        fi
    fi
}

validate_groups() {
    if ! groups | grep -q "\bkvm\b"; then
        log_error "User not in kvm group"
        log_info "Add with: sudo usermod -aG kvm \$USER"
        exit 1
    fi
    
    if ! groups | grep -q "\blibvirt\b"; then
        log_error "User not in libvirt group"
        log_info "Add with: sudo usermod -aG libvirt \$USER"
        exit 1
    fi
    
    log_success "Group membership validated"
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