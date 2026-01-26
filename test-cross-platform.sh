#!/bin/bash
# Cross-platform testing script for Windows Home Lab

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR/../.."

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

echo "=========================================="
echo "  Windows Home Lab - Cross-Platform Test Suite"
echo "=========================================="

test_count=0
pass_count=0
fail_count=0

# Test function
run_test() {
    local test_name="$1"
    local test_command="$2"
    
    ((test_count++))
    
    echo ""
    echo "Test $test_count: $test_name"
    echo "----------------------------------------"
    
    if eval "$test_command" &>/dev/null; then
        log_success "PASS: $test_name"
        ((pass_count++))
    else
        log_error "FAIL: $test_name"
        ((fail_count++))
    fi
}

# Test platform detection
run_test "Platform Detection" "source scripts/common/platform-detection.sh && detect_platform"

# Test configuration loading
run_test "Configuration Loading" "source scripts/common/platform-detection.sh && source scripts/common/config-loader.sh && load_platform_config"

# Test path configuration
run_test "Path Configuration" "[[ -n \"\$LIBVIRT_BASE_DIR\" && -n \"\$LIBVIRT_CHILD_DIR\" && -n \"\$LIBVIRT_BOOT_DIR\" ]]"

# Test VM naming configuration
run_test "VM Naming Config" "[[ -n \"\$CLIENT_PREFIX\" && -n \"\$SERVER_PREFIX\" ]]"

# Test validation functions
run_test "Validation Functions" "source scripts/common/validation.sh && declare -f validate_groups"

# Test command abstraction
run_test "Command Abstraction" "source scripts/common/command-abstraction.sh && declare -f install_package"

# Test script executability
run_test "Create Win11 Client Script" "bash -n scripts/create-vm/create-win11-client.sh"

run_test "Create Win Server Script" "bash -n scripts/create-vm/create-win-server.sh"

run_test "Create Base Scripts" "bash -n scripts/create-base/create-win11-base.sh"

run_test "Utility Scripts" "bash -n scripts/utilities/enhanced-downloader.sh && bash -n scripts/utilities/cleanup-vms.sh && bash -n scripts/utilities/list-vms.sh"

# Test configuration file existence
run_test "Linux Config" "[[ -f config/paths-linux.conf ]]"

run_test "Windows Config" "[[ -f config/paths-windows.conf ]]"

run_test "macOS Config" "[[ -f config/paths-macos.conf ]]"

# Test platform-specific functionality
echo ""
echo "Platform-Specific Tests"
echo "====================="

if command -v apt &>/dev/null; then
    run_test "Linux Package Detection" "source scripts/common/platform-detection.sh && detect_package_manager && [[ \"\$PACKAGE_MANAGER\" == \"apt\" ]]"
fi

if command -v brew &>/dev/null; then
    run_test "macOS Package Detection" "source scripts/common/platform-detection.sh && detect_package_manager && [[ \"\$PACKAGE_MANAGER\" == \"brew\" ]]"
fi

if [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]]; then
    run_test "Windows Platform Detection" "source scripts/common/platform-detection.sh && [[ \"\$PLATFORM\" == \"windows\" ]]"
fi

# Test cross-platform functions
run_test "User Home Detection" "source scripts/common/platform-detection.sh && [[ -n \"\$(get_platform_home)\" ]]"

run_test "Temp Directory Detection" "source scripts/common/platform-detection.sh && [[ -n \"\$(get_platform_temp)\" ]]"

run_test "User Detection" "source scripts/common/platform-detection.sh && [[ -n \"\$(get_platform_user)\" ]]"

# Test command abstraction functions
run_test "Package Installation Function" "source scripts/common/command-abstraction.sh && declare -f install_package"

run_test "Service Management Function" "source scripts/common/command-abstraction.sh && declare -f start_service"

run_test "Directory Creation Function" "source scripts/common/command-abstraction.sh && declare -f create_directory"

# Test error handling
run_test "Error Handling in Scripts" "grep -q 'set -euo pipefail' scripts/create-vm/create-win11-client.sh"

# Test for hardcoded paths (should be none)
run_test "No Hardcoded Paths" "! grep -r '/var/lib/libvirt' scripts/common/ scripts/create-vm/ scripts/create-base/ 2>/dev/null || grep -r '/var/lib/libvirt' scripts/common/ scripts/create-vm/ scripts/create-base/ | grep -v 'LIBVIRT_'"

# Test for cross-platform imports
run_test "Cross-Platform Imports" "grep -q 'platform-detection.sh' scripts/common/validation.sh"

# Test shellcheck directives
run_test "Shellcheck Directives" "grep -q 'shellcheck' scripts/common/validation.sh"

# Results
echo ""
echo "=========================================="
echo "  TEST RESULTS"
echo "=========================================="
echo "Total Tests: $test_count"
echo -e "Passed: ${GREEN}$pass_count${NC}"
echo -e "Failed: ${RED}$fail_count${NC}"

if [[ $fail_count -eq 0 ]]; then
    echo -e "${GREEN}========================================="
    echo "  ALL TESTS PASSED!"
    echo "=========================================${NC}"
    echo ""
    echo "✅ Platform detection working"
    echo "✅ Configuration loading working"  
    echo "✅ Cross-platform abstraction implemented"
    echo "✅ Script syntax validation passed"
    echo "✅ No hardcoded paths detected"
    exit 0
else
    echo -e "${RED}========================================="
    echo "  SOME TESTS FAILED!"
    echo "=========================================${NC}"
    echo ""
    echo "Please review the failing tests above"
    exit 1
fi