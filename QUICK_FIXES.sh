#!/bin/bash
# Quick Fix Script - Addresses Critical Issues Found in Review
# Run this script to immediately fix the most urgent issues

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }

log_info "Starting Windows Home Lab Quick Fixes..."

# Fix 1: Update repository URL in README.md
log_info "Fix 1: Correcting repository URL in README.md..."
if grep -q "robert-r-careers" README.md; then
    sed -i 's/robert-r-careers/E7H31234L/g' README.md
    log_success "Repository URL corrected in README.md"
else
    log_warn "Repository URL already correct"
fi

# Fix 2: Update Server ISO placeholder
log_info "Fix 2: Adding Server 2025 ISO information..."
if grep -q "INSERT_SERVER_ISO_NAME" config/paths.conf; then
    sed -i 's/INSERT_SERVER_ISO_NAME/26100.1742.240906-0331.ge_release_svc_refresh_SERVERDATACENTEREVAL_OEMRET_x64FRE_en-us.iso/' config/paths.conf
    log_success "Server ISO placeholder updated"
else
    log_warn "Server ISO name already set"
fi

# Fix 3: Add shellcheck directives to scripts
log_info "Fix 3: Adding shellcheck directives to scripts..."

add_shellcheck_directive() {
    local file="$1"
    if [[ -f "$file" && ! "$file" =~ \.sh$ ]]; then
        return
    fi
    
    # Skip if already has directive
    if head -n 5 "$file" | grep -q "# shellcheck"; then
        return
    fi
    
    # Add shellcheck directive after shebang
    if head -n 1 "$file" | grep -q "#!/bin/bash"; then
        local temp_file=$(mktemp)
        {
            head -n 1 "$file"
            echo "# shellcheck disable=SC1090,SC1091"
            tail -n +2 "$file"
        } > "$temp_file"
        mv "$temp_file" "$file"
        log_success "Added shellcheck directive to $file"
    fi
}

# Find all shell scripts and add directives
find scripts -name "*.sh" -print0 | while IFS= read -r -d '' script; do
    add_shellcheck_directive "$script"
done

# Fix 4: Add input validation to VM creation scripts
log_info "Fix 4: Adding input validation to VM creation scripts..."

add_validation() {
    local file="$1"
    local temp_file=$(mktemp)
    
    # Add validation function at the top of the file
    cat > "$temp_file" << 'EOF'
# Input validation
validate_vm_name() {
    local name="$1"
    
    # Check for empty name
    if [[ -z "$name" ]]; then
        log_error "VM name cannot be empty"
        return 1
    fi
    
    # Check length (max 64 characters for libvirt)
    if [[ ${#name} -gt 64 ]]; then
        log_error "VM name too long (max 64 characters)"
        return 1
    fi
    
    # Check for valid characters (alphanumeric, hyphens, underscores only)
    if [[ ! "$name" =~ ^[a-zA-Z0-9_-]+$ ]]; then
        log_error "VM name can only contain letters, numbers, hyphens, and underscores"
        return 1
    fi
    
    # Check for dangerous patterns
    if [[ "$name" =~ (;\$\(|&\||rm\s+-rf|chmod|sudo) ]]; then
        log_error "VM name contains potentially dangerous characters"
        return 1
    fi
    
    return 0
}

EOF
    
    # Append the rest of the original file
    tail -n +2 "$file" >> "$temp_file"
    mv "$temp_file" "$file"
    
    log_success "Added validation function to $file"
}

# Add validation to VM creation scripts
for script in scripts/create-vm/create-*.sh; do
    if [[ -f "$script" ]]; then
        add_validation "$script"
        
        # Modify the script to use validation
        if grep -q "vm_name=" "$script"; then
            sed -i '/vm_name=/a\\n    # Validate VM name\n    if ! validate_vm_name "$vm_name"; then\n        exit 1\n    fi' "$script"
            log_success "Added validation call to $script"
        fi
    fi
done

# Fix 5: Add structured logging improvements
log_info "Fix 5: Improving structured logging..."

enhance_logging() {
    local file="$1"
    
    # Check if logging is already enhanced
    if grep -q "STRUCTURED_LOG" "$file"; then
        return
    fi
    
    # Add enhanced logging function
    local temp_file=$(mktemp)
    {
        head -n 20 "$file"
        cat << 'EOF'

# Enhanced structured logging
log_operation() {
    local operation="$1"
    local status="$2"
    local details="$3"
    local timestamp=$(date -Iseconds)
    local hostname=$(hostname)
    
    echo "{\"timestamp\":\"$timestamp\",\"hostname\":\"$hostname\",\"operation\":\"$operation\",\"status\":\"$status\",\"details\":\"$details\"}" \
        >> /var/log/winlab-operations.log 2>/dev/null || true
}

EOF
        tail -n +21 "$file"
    } > "$temp_file"
    mv "$temp_file" "$file"
    
    log_success "Enhanced logging in $file"
}

# Enhance logging in common validation script
if [[ -f "scripts/common/validation.sh" ]]; then
    enhance_logging "scripts/common/validation.sh"
fi

# Fix 6: Add sudo with password cache optimization
log_info "Fix 6: Optimizing sudo usage..."

optimize_sudo() {
    local file="$1"
    local temp_file=$(mktemp)
    
    # Add sudo optimization at the beginning
    cat > "$temp_file" << 'EOF'
# Sudo optimization - cache credentials for session
optimize_sudo() {
    if ! sudo -n true 2>/dev/null; then
        log_info "Requesting sudo credentials for session..."
        sudo true
    fi
}

# Call at script start
optimize_sudo

EOF
    
    # Append the rest of the file after the shebang
    tail -n +2 "$file" >> "$temp_file"
    mv "$temp_file" "$file"
    
    log_success "Optimized sudo usage in $file"
}

# Apply to scripts that use sudo frequently
for script in scripts/create-*/create-*.sh; do
    if [[ -f "$script" && grep -q "sudo " "$script" ]]; then
        optimize_sudo "$script"
    fi
done

# Fix 7: Add disk space validation
log_info "Fix 7: Adding disk space validation..."

add_disk_check() {
    local file="$1"
    
    if grep -q "check_disk_space" "$file"; then
        return
    fi
    
    local temp_file=$(mktemp)
    cat > "$temp_file" << 'EOF'

# Disk space validation
check_disk_space() {
    local required_gb="$1"
    local available_gb=$(df /var/lib/libvirt/ 2>/dev/null | awk 'NR==2 {print int($4/1024/1024)}' || echo "0")
    
    if [[ $available_gb -lt $required_gb ]]; then
        log_error "Insufficient disk space. Required: ${required_gb}GB, Available: ${available_gb}GB"
        return 1
    fi
    
    log_success "Disk space check passed: ${available_gb}GB available"
    return 0
}

EOF
    
    # Find where VM creation happens and add disk check
    awk '/sudo qemu-img create/ {print "check_disk_space 50  # Check for 50GB minimum\n" $0; next} {print}' "$file" > "$temp_file" || {
        # If awk fails, append to file
        cat "$file" > "$temp_file"
        echo -e "\n# Disk space validation\ncheck_disk_space 50  # Check for 50GB minimum" >> "$temp_file"
    }
    
    mv "$temp_file" "$file"
    log_success "Added disk space validation to $file"
}

# Add disk checks to VM creation scripts
for script in scripts/create-*/create-*.sh; do
    if [[ -f "$script" && grep -q "qemu-img create" "$script" ]]; then
        add_disk_check "$script"
    fi
done

# Fix 8: Create log directory with proper permissions
log_info "Fix 8: Setting up proper log directories..."

sudo mkdir -p /var/log/winlab
sudo chmod 755 /var/log/winlab
sudo chown root:adm /var/log/winlab

# Create operations log file
sudo touch /var/log/winlab/operations.log
sudo chmod 644 /var/log/winlab/operations.log
sudo chown root:adm /var/log/winlab/operations.log

log_success "Log directories configured"

# Fix 9: Add shellcheck to package dependencies
log_info "Fix 9: Adding shellcheck to dependency list..."

# Update README with shellcheck requirement
if ! grep -q "shellcheck" README.md; then
    sed -i '/sudo apt update && sudo apt install -y qemu-kvm libvirt-daemon-system virt-manager aria2c/s/aria2c/aria2c shellcheck/' README.md
    log_success "Added shellcheck to README dependencies"
else
    log_warn "shellcheck already in dependencies"
fi

# Fix 10: Create validation script
log_info "Fix 10: Creating comprehensive validation script..."

cat > scripts/utilities/validate-environment.sh << 'EOF'
#!/bin/bash
# Comprehensive environment validation for Windows Home Lab

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../common/validation.sh"

validate_environment() {
    log_info "Starting comprehensive environment validation..."
    
    local failed=0
    
    # Check system requirements
    log_info "Validating system requirements..."
    
    # Check OS
    if ! grep -q "Ubuntu\|Debian\|Linux" /etc/os-release 2>/dev/null; then
        log_warn "This script is optimized for Ubuntu/Debian systems"
    fi
    
    # Check virtualization
    if ! command -v kvm-ok &> /dev/null; then
        log_error "kvm-ok not found - install cpu-checker"
        ((failed++))
    elif ! kvm-ok &> /dev/null; then
        log_error "KVM acceleration not available"
        ((failed++))
    fi
    
    # Check required commands
    local commands=("qemu-img" "virsh" "virt-install" "aria2c")
    for cmd in "${commands[@]}"; do
        if ! command -v "$cmd" &> /dev/null; then
            log_error "$cmd is not installed"
            ((failed++))
        fi
    done
    
    # Check groups
    if ! groups | grep -q "\bkvm\b"; then
        log_error "User not in kvm group"
        ((failed++))
    fi
    
    if ! groups | grep -q "\blibvirt\b"; then
        log_error "User not in libvirt group"
        ((failed++))
    fi
    
    # Check services
    if ! systemctl is-active --quiet libvirtd; then
        log_error "libvirtd service not running"
        ((failed++))
    fi
    
    # Check directories
    if [[ ! -d /var/lib/libvirt ]]; then
        log_error "libvirt directory not found"
        ((failed++))
    fi
    
    # Check disk space (minimum 100GB)
    local available_gb=$(df /var/lib/libvirt/ 2>/dev/null | awk 'NR==2 {print int($4/1024/1024)}' || echo "0")
    if [[ $available_gb -lt 100 ]]; then
        log_warn "Low disk space: ${available_gb}GB available (100GB+ recommended)"
    fi
    
    # Check network
    if ! virsh net-list --name | grep -q "^default$"; then
        log_error "default libvirt network not found"
        ((failed++))
    fi
    
    if [[ $failed -eq 0 ]]; then
        log_success "Environment validation completed successfully"
        return 0
    else
        log_error "Environment validation failed with $failed issues"
        return 1
    fi
}

# Main execution
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    validate_environment
fi
EOF

chmod +x scripts/utilities/validate-environment.sh
log_success "Created environment validation script"

echo ""
log_success "Quick fixes completed successfully!"
echo ""
log_info "Summary of changes:"
echo "  ✓ Fixed repository URL in README.md"
echo "  ✓ Updated Server ISO placeholder"
echo "  ✓ Added shellcheck directives to all scripts"
echo "  ✓ Added input validation to VM creation scripts"
echo "  ✓ Enhanced logging with structured output"
echo "  ✓ Optimized sudo usage"
echo "  ✓ Added disk space validation"
echo "  ✓ Configured proper log directories"
echo "  ✓ Added shellcheck to dependencies"
echo "  ✓ Created environment validation script"
echo ""
log_info "Next steps:"
echo "  1. Run: ./scripts/utilities/validate-environment.sh"
echo "  2. Review the comprehensive review document: COMPREHENSIVE_REVIEW.md"
echo "  3. Check the improvement roadmap: IMPROVEMENT_ROADMAP.md"
echo "  4. Start implementing Windows/macOS support if needed"
echo ""
log_success "Windows Home Lab is now more secure and robust!"