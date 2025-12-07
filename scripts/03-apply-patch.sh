#!/bin/bash
# =============================================================================
# 03-apply-patch.sh
# Apply the audio patch to kernel source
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
KERNEL_DIR="/usr/src/linux-${KERNEL_VERSION}"
FIX_DIR="/usr/src/16iax10h-audio-fix"
PATCH_FILE="$FIX_DIR/fix/patches/16iax10h-audio-linux-${KERNEL_VERSION}.patch"

echo ""
echo "=============================================="
echo "  Apply Audio Patch"
echo "=============================================="
echo ""

# Prerequisites check
info "Checking prerequisites..."

if [ ! -d "$KERNEL_DIR" ]; then
    error "Kernel source not found at $KERNEL_DIR. Run 02-download-kernel.sh first."
fi

if [ ! -d "$FIX_DIR" ]; then
    error "Fix repository not found at $FIX_DIR. Run 01-install-firmware.sh first."
fi

if [ ! -f "$PATCH_FILE" ]; then
    error "Patch file not found at $PATCH_FILE"
fi

# Cache sudo credentials
info "This script requires sudo privileges."
sudo -v || error "Failed to obtain sudo privileges"

# Keep sudo alive in background
(while true; do sudo -v; sleep 50; done) &
SUDO_PID=$!
trap "kill $SUDO_PID 2>/dev/null" EXIT

TOTAL_STEPS=3

# Step 1: Check if patch is already applied
step 1 $TOTAL_STEPS "Checking patch status..."
cd "$KERNEL_DIR"

# Check if already patched by looking for a marker file
if [ -f "$KERNEL_DIR/.audio_patch_applied" ]; then
    warning "Audio patch appears to already be applied."
    echo ""
    read -p "Re-apply patch anyway? [y/N] " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        info "Skipping patch application."
        echo ""
        echo "Next step: Run 04-configure-kernel.sh"
        exit 0
    fi
    # Try to reverse the patch first
    info "Attempting to reverse existing patch..."
    sudo patch -R -p1 < "$PATCH_FILE" 2>/dev/null || warning "Could not reverse patch (may be OK)"
fi

# Step 2: Copy patch to kernel directory
step 2 $TOTAL_STEPS "Copying patch file..."
sudo cp "$PATCH_FILE" "$KERNEL_DIR/" || error "Failed to copy patch"

# Step 3: Apply the patch
step 3 $TOTAL_STEPS "Applying audio patch..."
cd "$KERNEL_DIR"
sudo patch -p1 < "$(basename $PATCH_FILE)" || error "Failed to apply patch"

# Create marker file
sudo touch "$KERNEL_DIR/.audio_patch_applied"

echo ""
echo "=============================================="
success "Audio patch applied successfully!"
echo "=============================================="
echo ""
echo "The patch modifies 10 files to add AW88399 amplifier support."
echo ""
echo "Next step: Run 04-configure-kernel.sh"

