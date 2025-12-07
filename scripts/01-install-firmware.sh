#!/bin/bash
# =============================================================================
# 01-install-firmware.sh
# Clone the fix repository and install AW88399 firmware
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
FIX_REPO="https://github.com/nadimkobeissi/16iax10h-linux-sound-saga.git"
FIX_DIR="/usr/src/16iax10h-audio-fix"
FIRMWARE_DEST="/lib/firmware/aw88399_acf.bin"

echo ""
echo "=============================================="
echo "  Install AW88399 Firmware"
echo "=============================================="
echo ""

# Cache sudo credentials
info "This script requires sudo privileges."
sudo -v || error "Failed to obtain sudo privileges"

# Keep sudo alive in background
(while true; do sudo -v; sleep 50; done) &
SUDO_PID=$!
trap "kill $SUDO_PID 2>/dev/null" EXIT

TOTAL_STEPS=3

# Step 1: Clone or update the fix repository
step 1 $TOTAL_STEPS "Setting up fix repository..."
if [ -d "$FIX_DIR" ]; then
    info "Fix repository already exists at $FIX_DIR"
    cd "$FIX_DIR"
    info "Pulling latest changes..."
    sudo git pull || warning "Could not pull latest changes (may be offline)"
else
    # Check if it's in Downloads (old location)
    if [ -d "$HOME/Downloads/16iax10h-linux-sound-saga" ]; then
        info "Moving fix repo from Downloads to $FIX_DIR..."
        sudo mv "$HOME/Downloads/16iax10h-linux-sound-saga" "$FIX_DIR"
    else
        info "Cloning fix repository..."
        sudo git clone "$FIX_REPO" "$FIX_DIR" || error "Failed to clone repository"
    fi
fi

# Step 2: Verify firmware file exists in repo
step 2 $TOTAL_STEPS "Verifying firmware file..."
FIRMWARE_SRC="$FIX_DIR/fix/firmware/aw88399_acf.bin"
if [ ! -f "$FIRMWARE_SRC" ]; then
    error "Firmware file not found at $FIRMWARE_SRC"
fi
info "Firmware file found: $(ls -lh "$FIRMWARE_SRC" | awk '{print $5}')"

# Step 3: Install firmware
step 3 $TOTAL_STEPS "Installing firmware to /lib/firmware/..."
sudo cp -f "$FIRMWARE_SRC" "$FIRMWARE_DEST" || error "Failed to copy firmware"

# Verify installation
if [ -f "$FIRMWARE_DEST" ]; then
    success "Firmware installed successfully!"
else
    error "Firmware verification failed"
fi

echo ""
echo "=============================================="
success "Firmware installation complete!"
echo "=============================================="
echo ""
echo "Installed: $FIRMWARE_DEST"
echo "Size: $(ls -lh "$FIRMWARE_DEST" | awk '{print $5}')"
echo ""
echo "Next step: Run 02-download-kernel.sh (or skip if kernel source already exists)"

