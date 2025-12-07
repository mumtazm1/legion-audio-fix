#!/bin/bash
# =============================================================================
# 05-compile-kernel.sh
# Compile kernel and modules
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
JOBS=$(nproc)

echo ""
echo "=============================================="
echo "  Compile Kernel"
echo "=============================================="
echo ""

# Prerequisites check
if [ ! -d "$KERNEL_DIR" ]; then
    error "Kernel source not found at $KERNEL_DIR"
fi

if [ ! -f "$KERNEL_DIR/.config" ]; then
    error "Kernel config not found. Run 04-configure-kernel.sh first."
fi

cd "$KERNEL_DIR"

info "CPU cores detected: $JOBS"
info "Estimated time: 20-30 minutes on a fast CPU"
echo ""
warning "This will use significant CPU and may make your system slow."
echo ""
read -p "Start compilation? [Y/n] " -n 1 -r
echo ""
if [[ $REPLY =~ ^[Nn]$ ]]; then
    info "Compilation cancelled."
    exit 0
fi

# Cache sudo credentials (needed for write access to /usr/src)
info "This script requires sudo privileges."
sudo -v || error "Failed to obtain sudo privileges"

# Keep sudo alive in background
(while true; do sudo -v; sleep 50; done) &
SUDO_PID=$!
trap "kill $SUDO_PID 2>/dev/null" EXIT

TOTAL_STEPS=2
START_TIME=$(date +%s)

# Step 1: Compile kernel
step 1 $TOTAL_STEPS "Compiling kernel (this takes a while)..."
echo ""
sudo make -j$JOBS || error "Kernel compilation failed"

# Step 2: Compile modules
step 2 $TOTAL_STEPS "Compiling modules..."
echo ""
sudo make -j$JOBS modules || error "Module compilation failed"

END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))
MINUTES=$((DURATION / 60))
SECONDS=$((DURATION % 60))

echo ""
echo "=============================================="
success "Compilation complete!"
echo "=============================================="
echo ""
echo "Time taken: ${MINUTES}m ${SECONDS}s"
echo "Kernel image: $KERNEL_DIR/arch/x86/boot/bzImage"
echo ""
echo "Next step: Run 06-install-kernel.sh"

