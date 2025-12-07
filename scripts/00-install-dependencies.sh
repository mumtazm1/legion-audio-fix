#!/bin/bash
# =============================================================================
# 00-install-dependencies.sh
# Install build dependencies for kernel compilation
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

echo ""
echo "=============================================="
echo "  Install Build Dependencies"
echo "=============================================="
echo ""

# Cache sudo credentials
info "This script requires sudo privileges."
sudo -v || error "Failed to obtain sudo privileges"

# Keep sudo alive in background
(while true; do sudo -v; sleep 50; done) &
SUDO_PID=$!
trap "kill $SUDO_PID 2>/dev/null" EXIT

TOTAL_STEPS=2

step 1 $TOTAL_STEPS "Updating package lists..."
sudo apt update || error "Failed to update package lists"

step 2 $TOTAL_STEPS "Installing build dependencies..."
sudo apt install -y \
    build-essential \
    libncurses-dev \
    bison \
    flex \
    libssl-dev \
    libelf-dev \
    bc \
    dwarves \
    git \
    gawk || error "Failed to install dependencies"

echo ""
echo "=============================================="
success "Dependencies installed successfully!"
echo "=============================================="
echo ""
echo "Installed packages:"
echo "  - build-essential (compiler toolchain)"
echo "  - libncurses-dev (menuconfig)"
echo "  - bison, flex (parsers)"
echo "  - libssl-dev (signing)"
echo "  - libelf-dev (ELF support)"
echo "  - bc (build calculations)"
echo "  - dwarves (BTF generation)"
echo "  - git (cloning repos)"
echo "  - gawk (GNU AWK)"
echo ""
echo "Next step: Run 01-install-firmware.sh"

