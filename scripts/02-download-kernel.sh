#!/bin/bash
# =============================================================================
# 02-download-kernel.sh
# Download and extract kernel source
# =============================================================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Helper functions
info() { echo -e "${BLUE}[INFO]${NC} $1"; }
success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }
step() { echo -e "${BLUE}[$1/$2]${NC} $3"; }

# Configuration
KERNEL_VERSION="6.17.9"
KERNEL_URL="https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-${KERNEL_VERSION}.tar.xz"
KERNEL_DIR="/usr/src/linux-${KERNEL_VERSION}"

echo ""
echo "=============================================="
echo "  Download Kernel Source"
echo "=============================================="
echo ""

# Check if kernel source already exists
if [ -d "$KERNEL_DIR" ] && [ -f "$KERNEL_DIR/Makefile" ]; then
    warning "Kernel source already exists at $KERNEL_DIR"
    echo ""
    read -p "Skip download and use existing source? [Y/n] " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Nn]$ ]]; then
        success "Using existing kernel source at $KERNEL_DIR"
        echo ""
        echo "Next step: Run 03-apply-patch.sh"
        exit 0
    fi
fi

# Cache sudo credentials
info "This script requires sudo privileges."
sudo -v || error "Failed to obtain sudo privileges"

# Keep sudo alive in background
(while true; do sudo -v; sleep 50; done) &
SUDO_PID=$!
trap "kill $SUDO_PID 2>/dev/null" EXIT

TOTAL_STEPS=3
TEMP_DIR=$(mktemp -d)
trap "rm -rf $TEMP_DIR; kill $SUDO_PID 2>/dev/null" EXIT

# Step 1: Download kernel
step 1 $TOTAL_STEPS "Downloading kernel ${KERNEL_VERSION}..."
info "URL: $KERNEL_URL"
info "This may take a few minutes..."
wget -q --show-progress -O "$TEMP_DIR/linux-${KERNEL_VERSION}.tar.xz" "$KERNEL_URL" || error "Failed to download kernel"

# Step 2: Extract kernel
step 2 $TOTAL_STEPS "Extracting kernel source..."
info "Extracting to $KERNEL_DIR..."
cd "$TEMP_DIR"
tar -xf "linux-${KERNEL_VERSION}.tar.xz" || error "Failed to extract kernel"

# Step 3: Move to /usr/src/
step 3 $TOTAL_STEPS "Moving to /usr/src/..."
if [ -d "$KERNEL_DIR" ]; then
    warning "Removing existing $KERNEL_DIR..."
    sudo rm -rf "$KERNEL_DIR"
fi
sudo mv "linux-${KERNEL_VERSION}" "$KERNEL_DIR" || error "Failed to move kernel source"

# Set permissions
sudo chown -R root:root "$KERNEL_DIR"

# Verify
if [ -f "$KERNEL_DIR/Makefile" ]; then
    success "Kernel source extracted successfully!"
else
    error "Kernel extraction verification failed"
fi

echo ""
echo "=============================================="
success "Kernel source ready!"
echo "=============================================="
echo ""
echo "Location: $KERNEL_DIR"
echo "Version: $KERNEL_VERSION"
echo ""
echo "Next step: Run 03-apply-patch.sh"

