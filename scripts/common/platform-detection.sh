#!/bin/bash
# Cross-platform detection system for Windows Home Lab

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

# Core detection function
detect_platform() {
    PLATFORM=$(uname -s | tr '[:upper:]' '[:lower:]')
    ARCH=$(uname -m)
    DISTRO="unknown"
    PACKAGE_MANAGER="unknown"
    VIRT_BACKEND="unknown"
    
    # Detect OS type and distro
    case "$PLATFORM" in
        "linux")
            detect_linux_distro
            VIRT_BACKEND="kvm"
            ;;
        "darwin")  
            DISTRO="macos"
            PACKAGE_MANAGER="brew"
            VIRT_BACKEND="utm"
            ;;
        "mingw"*|"cygwin"*|"msys"*)
            PLATFORM="windows"
            PACKAGE_MANAGER="winget"
            VIRT_BACKEND="hyperv"
            ;;
    esac
    
    # Override with explicit detection for package managers
    detect_package_manager
    
    # Export all variables
    export PLATFORM ARCH DISTRO PACKAGE_MANAGER VIRT_BACKEND
    
    log_info "Detected: $PLATFORM $ARCH ($DISTRO) - $PACKAGE_MANAGER - $VIRT_BACKEND"
}

# Linux distribution detection
detect_linux_distro() {
    if [[ -f /etc/os-release ]]; then
        # Safe source with error handling
        if source /etc/os-release 2>/dev/null; then
            DISTRO=$ID
            
            # Handle ID_LIKE for derivative distros
            case "$ID_LIKE" in
                *"debian"*)
                    PACKAGE_MANAGER="apt"
                    ;;
                *"rhel"*|*"fedora"*)
                    PACKAGE_MANAGER="yum"
                    ;;
            esac
        else
            log_error "Failed to read /etc/os-release"
            return 1
        fi
    else
        log_error "Cannot detect Linux distribution - /etc/os-release not found"
        return 1
    fi
}

# Package manager detection
detect_package_manager() {
    # Override with explicit detection if needed
    if command -v apt &> /dev/null && [[ -d /etc/apt ]]; then
        PACKAGE_MANAGER="apt"
    elif command -v yum &> /dev/null && [[ -d /etc/yum ]]; then
        PACKAGE_MANAGER="yum"  
    elif command -v brew &> /dev/null; then
        PACKAGE_MANAGER="brew"
    elif command -v winget &> /dev/null; then
        PACKAGE_MANAGER="winget"
    fi
}

# Platform validation
validate_platform() {
    # Check if platform is supported
    case "$PLATFORM" in
        "linux"|"windows"|"darwin") 
            log_success "Platform $PLATFORM is supported"
            return 0
            ;;
        *)
            log_error "Unsupported platform: $PLATFORM"
            log_info "Supported platforms: Linux, Windows (via WSL2), macOS"
            return 1
            ;;
    esac
}

# Architecture validation
validate_architecture() {
    case "$ARCH" in
        "x86_64"|"amd64")
            log_success "x86_64 architecture supported"
            return 0
            ;;
        "aarch64"|"arm64")
            log_success "ARM64 architecture supported"
            return 0
            ;;
        *)
            log_error "Unsupported architecture: $ARCH"
            log_info "Supported architectures: x86_64, ARM64"
            return 1
            ;;
    esac
}

# Check virtualization support
check_virtualization_support() {
    case "$PLATFORM" in
        "linux")
            if command -v kvm-ok &> /dev/null; then
                if kvm-ok &> /dev/null; then
                    log_success "KVM acceleration is available"
                    return 0
                else
                    log_warn "KVM acceleration not available - will be slower"
                    return 1
                fi
            else
                log_warn "kvm-ok not installed - cannot verify KVM support"
                return 1
            fi
            ;;
        "darwin")
            # macOS always supports virtualization on supported hardware
            log_success "macOS virtualization framework is available"
            return 0
            ;;
        "windows")
            # Check Hyper-V availability
            if command -v systeminfo &> /dev/null; then
                if systeminfo | grep -q "Hyper-V Requirements:"; then
                    log_success "Hyper-V is available"
                    return 0
                else
                    log_warn "Hyper-V requirements not met"
                    return 1
                fi
            else
                log_warn "Cannot verify Hyper-V availability"
                return 1
            fi
            ;;
    esac
}

# Get platform-specific user
get_platform_user() {
    case "$PLATFORM" in
        "linux"|"darwin")
            echo "$USER"
            ;;
        "windows")
            echo "$USERNAME"
            ;;
        *)
            echo "$USER"
            ;;
    esac
}

# Get platform-specific home directory
get_platform_home() {
    case "$PLATFORM" in
        "linux"|"darwin")
            echo "$HOME"
            ;;
        "windows")
            echo "$USERPROFILE"
            ;;
        *)
            echo "$HOME"
            ;;
    esac
}

# Get platform-specific temp directory
get_platform_temp() {
    case "$PLATFORM" in
        "linux"|"darwin")
            echo "/tmp"
            ;;
        "windows")
            echo "$TEMP"
            ;;
        *)
            echo "/tmp"
            ;;
    esac
}

# Full platform detection and validation
detect_full_platform() {
    log_info "Starting platform detection..."
    
    detect_platform || return 1
    validate_platform || return 1
    validate_architecture || return 1
    check_virtualization_support
    
    log_success "Platform detection completed successfully"
    
    # Display summary
    echo ""
    echo "=== Platform Summary ==="
    echo "OS: $PLATFORM"
    echo "Distribution: $DISTRO"
    echo "Architecture: $ARCH"
    echo "Package Manager: $PACKAGE_MANAGER"
    echo "Virtualization Backend: $VIRT_BACKEND"
    echo "User: $(get_platform_user)"
    echo "Home Directory: $(get_platform_home)"
    echo "Temp Directory: $(get_platform_temp)"
    echo "========================"
    
    return 0
}

# Export functions for use in other scripts
export -f detect_platform detect_linux_distro detect_package_manager
export -f validate_platform validate_architecture check_virtualization_support
export -f get_platform_user get_platform_home get_platform_temp
export -f detect_full_platform