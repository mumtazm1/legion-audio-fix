#!/bin/bash
# =============================================================================
# 06-install-kernel.sh
# Install kernel, modules, and rebuild NVIDIA DKMS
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
KERNEL_DIR="/usr/src/linux-6.17.9"
KERNEL_VERSION="6.17.9+"
JOBS=$(nproc)

echo ""
echo "=============================================="
echo "  Install Kernel"
echo "=============================================="
echo ""

# Prerequisites check
if [ ! -f "$KERNEL_DIR/arch/x86/boot/bzImage" ]; then
    error "Compiled kernel not found. Run 05-compile-kernel.sh first."
fi

# Cache sudo credentials
info "This script requires sudo privileges."
sudo -v || error "Failed to obtain sudo privileges"

# Keep sudo alive in background
(while true; do sudo -v; sleep 50; done) &
SUDO_PID=$!
trap "kill $SUDO_PID 2>/dev/null" EXIT

cd "$KERNEL_DIR"

# Detect NVIDIA driver
NVIDIA_VERSION=""
if command -v nvidia-smi &> /dev/null; then
    NVIDIA_VERSION=$(dkms status | grep nvidia | head -1 | grep -oP 'nvidia/\K[0-9.]+' || echo "")
fi

if [ -n "$NVIDIA_VERSION" ]; then
    info "NVIDIA driver detected: $NVIDIA_VERSION"
    TOTAL_STEPS=4
else
    info "No NVIDIA driver detected"
    TOTAL_STEPS=2
fi

# Step 1: Install modules
step 1 $TOTAL_STEPS "Installing kernel modules..."
sudo make -j$JOBS modules_install || error "Failed to install modules"

# Step 2: Install kernel
step 2 $TOTAL_STEPS "Installing kernel..."
# Note: This may fail with DKMS error if NVIDIA is installed, but kernel is still installed
sudo make install 2>&1 || {
    warning "make install reported an error (this may be OK if DKMS failed)"
    info "Checking if kernel was installed anyway..."
    if [ ! -f "/boot/vmlinuz-${KERNEL_VERSION}" ]; then
        error "Kernel installation failed - vmlinuz not found in /boot"
    fi
    info "Kernel files are present in /boot - continuing"
}

# Step 3: Fix DKMS symlink
if [ -n "$NVIDIA_VERSION" ]; then
    step 3 $TOTAL_STEPS "Fixing DKMS build symlink..."
    
    # Remove old symlink if it exists
    if [ -L "/lib/modules/${KERNEL_VERSION}/build" ]; then
        sudo rm "/lib/modules/${KERNEL_VERSION}/build"
    fi
    
    # Create correct symlink
    sudo ln -s "$KERNEL_DIR" "/lib/modules/${KERNEL_VERSION}/build"
    info "DKMS symlink updated to point to $KERNEL_DIR"
    
    # Step 4: Rebuild NVIDIA
    step 4 $TOTAL_STEPS "Rebuilding NVIDIA driver for new kernel..."
    
    # Remove failed build if exists
    sudo dkms remove nvidia/$NVIDIA_VERSION -k $KERNEL_VERSION 2>/dev/null || true
    
    # Build and install
    info "Building NVIDIA $NVIDIA_VERSION for kernel $KERNEL_VERSION..."
    sudo dkms build nvidia/$NVIDIA_VERSION -k $KERNEL_VERSION || error "NVIDIA build failed"
    
    info "Installing NVIDIA module..."
    sudo dkms install nvidia/$NVIDIA_VERSION -k $KERNEL_VERSION || error "NVIDIA install failed"
    
    success "NVIDIA driver rebuilt successfully"
fi

echo ""
echo "=============================================="
success "Kernel installation complete!"
echo "=============================================="
echo ""
echo "Installed files:"
ls -la /boot/*${KERNEL_VERSION}* 2>/dev/null || echo "  (check /boot manually)"
echo ""
echo "Next step: Run 07-setup-bootloader.sh"

