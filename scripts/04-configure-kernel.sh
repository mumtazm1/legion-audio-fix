#!/bin/bash
# =============================================================================
# 04-configure-kernel.sh
# Configure kernel with audio modules enabled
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

echo ""
echo "=============================================="
echo "  Configure Kernel"
echo "=============================================="
echo ""

# Prerequisites check
if [ ! -d "$KERNEL_DIR" ]; then
    error "Kernel source not found at $KERNEL_DIR"
fi

if [ ! -f "$KERNEL_DIR/.audio_patch_applied" ]; then
    warning "Audio patch marker not found. Run 03-apply-patch.sh first."
fi

# Cache sudo credentials
info "This script requires sudo privileges."
sudo -v || error "Failed to obtain sudo privileges"

# Keep sudo alive in background
(while true; do sudo -v; sleep 50; done) &
SUDO_PID=$!
trap "kill $SUDO_PID 2>/dev/null" EXIT

cd "$KERNEL_DIR"
TOTAL_STEPS=4

# Step 1: Copy current kernel config
step 1 $TOTAL_STEPS "Copying current kernel config as base..."
CURRENT_CONFIG="/boot/config-$(uname -r)"
if [ -f "$CURRENT_CONFIG" ]; then
    sudo cp "$CURRENT_CONFIG" .config || error "Failed to copy config"
    info "Copied config from $CURRENT_CONFIG"
else
    warning "Current kernel config not found, using default"
    sudo make defconfig
fi

# Step 2: Update config for new kernel
step 2 $TOTAL_STEPS "Updating config for kernel compatibility..."
sudo make olddefconfig || error "Failed to run olddefconfig"

# Step 3: Enable audio modules
step 3 $TOTAL_STEPS "Enabling required audio modules..."

# AW88399 modules
sudo ./scripts/config --module SND_HDA_SCODEC_AW88399
sudo ./scripts/config --module SND_HDA_SCODEC_AW88399_I2C
sudo ./scripts/config --module SND_SOC_AW88399

# Intel SOF modules
sudo ./scripts/config --enable SND_SOC_SOF_INTEL_TOPLEVEL
sudo ./scripts/config --module SND_SOC_SOF_INTEL_COMMON
sudo ./scripts/config --module SND_SOC_SOF_INTEL_MTL
sudo ./scripts/config --module SND_SOC_SOF_INTEL_LNL

info "Audio modules enabled"

# Step 4: Fix Ubuntu certificate issues
step 4 $TOTAL_STEPS "Fixing certificate configuration (Ubuntu-specific)..."
sudo ./scripts/config --disable SYSTEM_TRUSTED_KEYS
sudo ./scripts/config --disable SYSTEM_REVOCATION_KEYS
sudo ./scripts/config --set-str SYSTEM_TRUSTED_KEYS ""
sudo ./scripts/config --set-str SYSTEM_REVOCATION_KEYS ""

info "Certificate configuration fixed"

# Verify key configs
echo ""
info "Verifying configuration..."
echo ""
echo "Audio module settings:"
grep -E "SND_HDA_SCODEC_AW88399|SND_SOC_AW88399|SND_SOC_SOF_INTEL" .config | head -10

echo ""
echo "=============================================="
success "Kernel configured successfully!"
echo "=============================================="
echo ""
echo "Configuration saved to: $KERNEL_DIR/.config"
echo ""
echo "Next step: Run 05-compile-kernel.sh (this will take 20-30 minutes)"

