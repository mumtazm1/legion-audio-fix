#!/bin/bash
# =============================================================================
# 07-setup-bootloader.sh
# Generate initramfs and update GRUB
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
KERNEL_VERSION="6.17.9+"

echo ""
echo "=============================================="
echo "  Setup Bootloader"
echo "=============================================="
echo ""

# Check kernel is installed
if [ ! -f "/boot/vmlinuz-${KERNEL_VERSION}" ]; then
    error "Kernel not found in /boot. Run 06-install-kernel.sh first."
fi

# Cache sudo credentials
info "This script requires sudo privileges."
sudo -v || error "Failed to obtain sudo privileges"

# Keep sudo alive in background
(while true; do sudo -v; sleep 50; done) &
SUDO_PID=$!
trap "kill $SUDO_PID 2>/dev/null" EXIT

TOTAL_STEPS=2

# Step 1: Generate initramfs
step 1 $TOTAL_STEPS "Generating initramfs..."
info "This is required to avoid kernel panic on boot"
sudo update-initramfs -c -k $KERNEL_VERSION || error "Failed to generate initramfs"

# Verify initramfs was created
if [ ! -f "/boot/initrd.img-${KERNEL_VERSION}" ]; then
    error "initramfs was not created"
fi
info "initramfs created: /boot/initrd.img-${KERNEL_VERSION}"

# Step 2: Update GRUB
step 2 $TOTAL_STEPS "Updating GRUB bootloader..."
sudo update-grub || error "Failed to update GRUB"

echo ""
echo "=============================================="
success "Bootloader setup complete!"
echo "=============================================="
echo ""
echo "Boot files ready:"
ls -la /boot/*${KERNEL_VERSION}*
echo ""
echo "=============================================="
warning "IMPORTANT: Before rebooting!"
echo "=============================================="
echo ""
echo "1. You MUST disable Secure Boot in BIOS:"
echo "   - Reboot and press F2 to enter BIOS"
echo "   - Navigate to Security → Secure Boot"
echo "   - Disable Secure Boot"
echo "   - Save and exit"
echo ""
echo "2. After disabling Secure Boot, reboot normally"
echo ""
echo "3. If GRUB doesn't default to the new kernel:"
echo "   - Select 'Advanced options for Ubuntu'"
echo "   - Choose 'Ubuntu, with Linux ${KERNEL_VERSION}'"
echo ""
echo "4. After booting into the new kernel, run:"
echo "   ./08-configure-audio.sh"
echo ""
read -p "Ready to reboot? [y/N] " -n 1 -r
echo ""
if [[ $REPLY =~ ^[Yy]$ ]]; then
    info "Rebooting in 5 seconds... (Ctrl+C to cancel)"
    sleep 5
    sudo reboot
else
    info "Reboot cancelled. Run 'sudo reboot' when ready."
fi

