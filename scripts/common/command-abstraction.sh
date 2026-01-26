#!/bin/bash
# Cross-platform command abstraction layer for Windows Home Lab

# Import logging functions (assuming they're in validation.sh)
if declare -f log_info >/dev/null; then
    # Functions already available
    true
else
    # Define fallback logging functions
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

# ===================================================================
# PACKAGE MANAGEMENT
# ===================================================================

# Install package using platform-appropriate package manager
install_package() {
    local package="$1"
    local extra_args="${2:-}"
    
    log_info "Installing $package using $PACKAGE_MANAGER..."
    
    case "$PACKAGE_MANAGER" in
        "apt")
            sudo apt-get update && sudo apt-get install -y $extra_args "$package"
            ;;
        "yum")
            sudo yum install -y $extra_args "$package"
            ;;
        "dnf")
            sudo dnf install -y $extra_args "$package"
            ;;
        "pacman")
            sudo pacman -S --noconfirm $extra_args "$package"
            ;;
        "brew")
            if [[ $(id -u) -eq 0 ]]; then
                # Running as root
                brew install $extra_args "$package"
            else
                brew install $extra_args "$package"
            fi
            ;;
        "winget")
            winget install --accept-package-agreements --accept-source-agreements $extra_args "$package"
            ;;
        "chocolatey")
            choco install -y $extra_args "$package"
            ;;
        *)
            log_error "Unsupported package manager: $PACKAGE_MANAGER"
            log_info "Manual installation required for: $package"
            return 1
            ;;
    esac
    
    if [[ $? -eq 0 ]]; then
        log_success "Package $package installed successfully"
        return 0
    else
        log_error "Failed to install package: $package"
        return 1
    fi
}

# Update package cache
update_package_cache() {
    log_info "Updating package cache using $PACKAGE_MANAGER..."
    
    case "$PACKAGE_MANAGER" in
        "apt")
            sudo apt-get update
            ;;
        "yum")
            sudo yum makecache
            ;;
        "dnf")
            sudo dnf makecache
            ;;
        "pacman")
            sudo pacman -Sy
            ;;
        "brew")
            brew update
            ;;
        "winget")
            winget source update
            ;;
        "chocolatey")
            choco update
            ;;
        *)
            log_warn "Package cache update not implemented for: $PACKAGE_MANAGER"
            return 1
            ;;
    esac
}

# Check if package is installed
is_package_installed() {
    local package="$1"
    
    case "$PACKAGE_MANAGER" in
        "apt")
            dpkg -l | grep -q "^ii.*$package"
            ;;
        "yum"|"dnf")
            rpm -qa | grep -q "$package"
            ;;
        "pacman")
            pacman -Qi "$package" &>/dev/null
            ;;
        "brew")
            brew list | grep -q "^$package$"
            ;;
        "winget")
            winget list | grep -qi "$package"
            ;;
        "chocolatey")
            choco list --local-only | grep -qi "$package"
            ;;
        *)
            command -v "$package" &> /dev/null
            ;;
    esac
}

# ===================================================================
# USER/GROUP MANAGEMENT
# ===================================================================

# Ensure user is in required groups
ensure_groups() {
    local groups="$1"
    
    case "$PLATFORM" in
        "linux")
            ensure_linux_groups "$groups"
            ;;
        "windows")
            ensure_windows_privileges "$groups"
            ;;
        "macos")
            ensure_macos_permissions "$groups"
            ;;
        *)
            log_error "Group management not implemented for: $PLATFORM"
            return 1
            ;;
    esac
}

# Linux group management
ensure_linux_groups() {
    local groups="$1"
    local current_user=$(whoami)
    
    IFS=',' read -ra group_array <<< "$groups"
    
    for group in "${group_array[@]}"; do
        if ! groups | grep -q "\b${group}\b"; then
            log_info "Adding user $current_user to group $group..."
            sudo usermod -aG "$group" "$current_user"
            
            if [[ $? -eq 0 ]]; then
                log_success "Added to group: $group"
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

# Windows privilege management
ensure_windows_privileges() {
    local privileges="$1"
    
    IFS=',' read -ra priv_array <<< "$privileges"
    
    for priv in "${priv_array[@]}"; do
        log_info "Checking Windows privilege: $priv"
        
        case "$priv" in
            "hyper-v"|"hyperv")
                # Check if Hyper-V is enabled and user has permissions
                if PowerShell -Command "Get-ComputerInfo | Select-Object HyperV*" 2>/dev/null | grep -q "True"; then
                    log_success "Hyper-V is available"
                else
                    log_error "Hyper-V is not available or enabled"
                    return 1
                fi
                ;;
            "admin")
                # Check if running as administrator
                if [[ -n "$PSVersionTable" ]]; then
                    if PowerShell -Command "[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)" 2>/dev/null | grep -q "True"; then
                        log_success "Running with administrator privileges"
                    else
                        log_warn "Not running as administrator - some operations may fail"
                    fi
                fi
                ;;
        esac
    done
}

# macOS permission management
ensure_macos_permissions() {
    local permissions="$1"
    
    IFS=',' read -ra perm_array <<< "$permissions"
    
    for perm in "${perm_array[@]}"; do
        log_info "Checking macOS permission: $perm"
        
        case "$perm" in
            "virtualization")
                # Check if virtualization is available
                if sysctl -n hw.optional.arm64 2>/dev/null | grep -q "1" || sysctl -n machdep.cpu.features 2>/dev/null | grep -q "VMX"; then
                    log_success "Virtualization is available"
                else
                    log_error "Virtualization is not available on this Mac"
                    return 1
                fi
                ;;
            "admin")
                if [[ $(id -u) -eq 0 ]]; then
                    log_success "Running with administrator privileges"
                else
                    log_warn "Not running as administrator - some operations may require sudo"
                fi
                ;;
        esac
    done
}

# ===================================================================
# SERVICE MANAGEMENT
# ===================================================================

# Start and enable service
start_service() {
    local service="$1"
    
    log_info "Starting service: $service"
    
    case "$PLATFORM" in
        "linux")
            if command -v systemctl &> /dev/null; then
                sudo systemctl start "$service"
                sudo systemctl enable "$service"
            elif command -v service &> /dev/null; then
                sudo service "$service" start
                sudo chkconfig "$service" on
            else
                log_error "No suitable service manager found"
                return 1
            fi
            ;;
        "windows")
            if command -v PowerShell &> /dev/null; then
                PowerShell -Command "Start-Service -Name '$service' -ErrorAction SilentlyContinue; Set-Service -Name '$service' -StartupType Automatic"
            else
                log_error "PowerShell not available for service management"
                return 1
            fi
            ;;
        "macos")
            # macOS uses launchd
            local plist="/Library/LaunchDaemons/com.$service.plist"
            if [[ -f "$plist" ]]; then
                sudo launchctl load "$plist"
                sudo launchctl start "com.$service"
            else
                log_error "Launch daemon not found: $plist"
                return 1
            fi
            ;;
        *)
            log_error "Service management not implemented for: $PLATFORM"
            return 1
            ;;
    esac
}

# Stop service
stop_service() {
    local service="$1"
    
    log_info "Stopping service: $service"
    
    case "$PLATFORM" in
        "linux")
            if command -v systemctl &> /dev/null; then
                sudo systemctl stop "$service"
            elif command -v service &> /dev/null; then
                sudo service "$service" stop
            else
                log_error "No suitable service manager found"
                return 1
            fi
            ;;
        "windows")
            if command -v PowerShell &> /dev/null; then
                PowerShell -Command "Stop-Service -Name '$service' -Force -ErrorAction SilentlyContinue"
            else
                log_error "PowerShell not available for service management"
                return 1
            fi
            ;;
        "macos")
            sudo launchctl stop "com.$service"
            ;;
        *)
            log_error "Service management not implemented for: $PLATFORM"
            return 1
            ;;
    esac
}

# Check service status
check_service_status() {
    local service="$1"
    
    case "$PLATFORM" in
        "linux")
            if command -v systemctl &> /dev/null; then
                systemctl is-active "$service" &>/dev/null
            elif command -v service &> /dev/null; then
                service "$service" status &>/dev/null | grep -q "running"
            else
                return 1
            fi
            ;;
        "windows")
            if command -v PowerShell &> /dev/null; then
                PowerShell -Command "Get-Service -Name '$service' -ErrorAction SilentlyContinue | Select-Object Status | ForEach-Object { $_.Status -eq 'Running' }"
            else
                return 1
            fi
            ;;
        "macos")
            launchctl list | grep -q "com.$service"
            ;;
        *)
            return 1
            ;;
    esac
}

# ===================================================================
# FILE SYSTEM OPERATIONS
# ===================================================================

# Create directory with proper permissions
create_directory() {
    local dir="$1"
    local owner="${2:-}"
    local mode="${3:-755}"
    
    if [[ ! -d "$dir" ]]; then
        log_info "Creating directory: $dir"
        sudo mkdir -p "$dir"
        sudo chmod "$mode" "$dir"
        
        if [[ -n "$owner" ]]; then
            sudo chown "$owner" "$dir"
        fi
        
        log_success "Directory created: $dir"
    else
        log_success "Directory already exists: $dir"
    fi
}

# Set proper ownership for VM files
set_vm_ownership() {
    local path="$1"
    local owner="${2:-}"
    
    if [[ -z "$owner" ]]; then
        case "$PLATFORM" in
            "linux")
                owner="libvirt-qemu:kvm"
                ;;
            "windows")
                # Windows uses different ownership model
                return 0
                ;;
            "macos")
                owner="$(whoami):staff"
                ;;
        esac
    fi
    
    if [[ -f "$path" || -d "$path" ]]; then
        log_info "Setting ownership for $path to $owner"
        sudo chown -R "$owner" "$path"
        
        if [[ $? -eq 0 ]]; then
            log_success "Ownership set for: $path"
        else
            log_error "Failed to set ownership for: $path"
            return 1
        fi
    fi
}

# ===================================================================
# COMMAND VALIDATION
# ===================================================================

# Check if command exists, install if needed
validate_command() {
    local cmd="$1"
    local package="${2:-$cmd}"
    
    if ! command -v "$cmd" &> /dev/null; then
        log_error "$cmd is required but not installed"
        log_info "Installing: $package"
        install_package "$package"
        
        if [[ $? -eq 0 ]]; then
            log_success "$cmd is now available"
            return 0
        else
            log_error "Failed to install $cmd"
            return 1
        fi
    else
        log_success "$cmd is available"
        return 0
    fi
}

# Export all functions for use in other scripts
export -f install_package update_package_cache is_package_installed
export -f ensure_groups ensure_linux_groups ensure_windows_privileges ensure_macos_permissions
export -f start_service stop_service check_service_status
export -f create_directory set_vm_ownership
export -f validate_command