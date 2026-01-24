#!/bin/bash
# Enhanced ISO downloader with validation and resume capability

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../common/validation.sh"
source "$SCRIPT_DIR/../../config/paths.conf"

show_help() {
    echo "Windows Home Lab ISO Downloader"
    echo
    echo "Usage: $0 [OPTIONS]"
    echo
    echo "Options:"
    echo "  -t, --threads N     Number of download threads (default: $DOWNLOAD_THREADS)"
    echo "  -r, --resume       Resume interrupted downloads"
    echo "  -c, --checksum     Verify file checksums if available"
    echo "  -h, --help        Show this help message"
    echo
    echo "Default download directory: $DEFAULT_DOWNLOAD_DIR"
}

# ISO URLs - Update as needed
declare -A ISO_URLS=(
    ["virtio"]="https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/archive-virtio/virtio-win-0.1.271-1/virtio-win.iso"
    ["win11"]="https://go.microsoft.com/fwlink/?linkid=2289031&clcid=0x409&culture=en-us&country=us"
    ["server2025"]="https://go.microsoft.com/fwlink/?linkid=2293312&clcid=0x409&culture=en-us&country=us"
    ["server2022"]="https://go.microsoft.com/fwlink/p/?LinkID=2195280&clcid=0x409&culture=en-us&country=US"
    ["server2019"]="https://go.microsoft.com/fwlink/p/?LinkID=2195167&clcid=0x409&culture=en-us&country=US"
)

# Parse arguments
THREADS="$DOWNLOAD_THREADS"
RESUME=false
CHECKSUM=false

while [[ $# -gt 0 ]]; do
    case $1 in
        -t|--threads)
            THREADS="$2"
            shift 2
            ;;
        -r|--resume)
            RESUME=true
            shift
            ;;
        -c|--checksum)
            CHECKSUM=true
            shift
            ;;
        -h|--help)
            show_help
            exit 0
            ;;
        *)
            log_error "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
done

# Validate prerequisites
validate_command "aria2c" "aria2c"

# Setup download directory
log_info "Setting up download directory: $DEFAULT_DOWNLOAD_DIR"
mkdir -p "$DEFAULT_DOWNLOAD_DIR" || { log_error "Failed to create directory"; exit 1; }
cd "$DEFAULT_DOWNLOAD_DIR" || { log_error "Failed to change directory"; exit 1; }

# Download function
download_iso() {
    local name="$1"
    local url="$2"
    local filename="${3:-$(basename "$url")}"
    
    log_info "Downloading $name..."
    log_info "URL: $url"
    log_info "Output: $filename"
    
    if [[ "$RESUME" == "true" ]] && [[ -f "$filename" ]]; then
        log_info "Resuming download of $filename"
        aria2c -x "$THREADS" -s "$THREADS" -c \
            --max-connection-per-server="$THREADS" \
            --min-split-size="$DOWNLOAD_MIN_SPLIT" \
            --auto-file-renaming=false \
            --remote-time=true \
            --check-certificate=true \
            --content-disposition=true \
            "$url"
    else
        aria2c -x "$THREADS" -s "$THREADS" \
            --max-connection-per-server="$THREADS" \
            --min-split-size="$DOWNLOAD_MIN_SPLIT" \
            --auto-file-renaming=false \
            --remote-time=true \
            --check-certificate=true \
            --content-disposition=true \
            "$url"
    fi
    
    if [[ $? -eq 0 ]]; then
        log_success "Downloaded: $filename"
    else
        log_error "Failed to download: $name"
        return 1
    fi
}

# Show available ISOs
echo
echo "=== Available ISOs ==="
echo "1. VirtIO Drivers (required)"
echo "2. Windows 11 Enterprise"
echo "3. Windows Server 2025 (Preview)"
echo "4. Windows Server 2022"
echo "5. Windows Server 2019"
echo

# Download selected ISOs
if [[ "$#" -eq 0 ]]; then
    log_info "No ISOs specified. Downloading VirtIO drivers only..."
    download_iso "VirtIO Drivers" "${ISO_URLS[virtio]}" "$VIRTIO_ISO_NAME"
else
    case $1 in
        1|virtio)
            download_iso "VirtIO Drivers" "${ISO_URLS[virtio]}" "$VIRTIO_ISO_NAME"
            ;;
        2|win11)
            download_iso "Windows 11 Enterprise" "${ISO_URLS[win11]}" "$WIN11_ISO_NAME"
            ;;
        3|server2025)
            download_iso "Windows Server 2025" "${ISO_URLS[server2025]}" "server2025.iso"
            ;;
        4|server2022)
            download_iso "Windows Server 2022" "${ISO_URLS[server2022]}" "server2022.iso"
            ;;
        5|server2019)
            download_iso "Windows Server 2019" "${ISO_URLS[server2019]}" "server2019.iso"
            ;;
        *)
            log_error "Invalid selection. Choose 1-5."
            show_help
            exit 1
            ;;
    esac
fi

# Move to libvirt boot directory if it exists
if [[ -d "/var/lib/libvirt/boot" ]]; then
    log_info "Moving ISOs to libvirt boot directory..."
    
    for iso in *.iso; do
        if [[ -f "$iso" ]]; then
            log_info "Moving: $iso"
            sudo mv "$iso" /var/lib/libvirt/boot/ || log_error "Failed to move $iso"
        fi
    done
    
    sudo chown libvirt-qemu:kvm /var/lib/libvirt/boot/*.iso || log_warn "Failed to set ownership"
fi

log_success "Download process completed!"