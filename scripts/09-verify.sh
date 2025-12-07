#!/bin/bash
# =============================================================================
# 09-verify.sh
# Verify audio setup is working correctly
# =============================================================================

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Helper functions
info() { echo -e "${BLUE}[INFO]${NC} $1"; }
success() { echo -e "${GREEN}[✓]${NC} $1"; }
warning() { echo -e "${YELLOW}[!]${NC} $1"; }
fail() { echo -e "${RED}[✗]${NC} $1"; }

echo ""
echo "=============================================="
echo "  Verify Audio Setup"
echo "=============================================="
echo ""

ERRORS=0

# Check 1: Kernel version
echo "Checking kernel version..."
KERNEL=$(uname -r)
if [[ "$KERNEL" == *"6.17.9"* ]]; then
    success "Kernel: $KERNEL"
else
    fail "Kernel: $KERNEL (expected 6.17.9+)"
    ((ERRORS++))
fi

# Check 2: AW88399 modules
echo ""
echo "Checking AW88399 modules..."
AW_MODULES=$(lsmod | grep -c aw88 || echo "0")
if [ "$AW_MODULES" -gt 0 ]; then
    success "AW88399 modules loaded ($AW_MODULES modules)"
    lsmod | grep aw88 | awk '{print "       - " $1}'
else
    fail "AW88399 modules not loaded"
    ((ERRORS++))
fi

# Check 3: Firmware
echo ""
echo "Checking firmware..."
if [ -f "/lib/firmware/aw88399_acf.bin" ]; then
    success "Firmware present: /lib/firmware/aw88399_acf.bin"
else
    fail "Firmware missing"
    ((ERRORS++))
fi

# Check 4: Sound cards
echo ""
echo "Checking sound cards..."
if cat /proc/asound/cards | grep -q "HDA Intel PCH"; then
    success "HDA Intel PCH detected"
    cat /proc/asound/cards | grep -E "^\s*[0-9]" | while read line; do
        echo "       $line"
    done
else
    fail "HDA Intel PCH not found"
    ((ERRORS++))
fi

# Check 5: NVIDIA driver (if applicable)
echo ""
echo "Checking NVIDIA driver..."
if command -v nvidia-smi &> /dev/null; then
    if nvidia-smi &> /dev/null; then
        GPU=$(nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null | head -1)
        success "NVIDIA driver working: $GPU"
    else
        fail "NVIDIA driver installed but not working"
        ((ERRORS++))
    fi
else
    info "NVIDIA driver not installed (OK if no NVIDIA GPU)"
fi

# Check 6: WirePlumber config
echo ""
echo "Checking WirePlumber configuration..."
WP_CONFIG="$HOME/.config/wireplumber/wireplumber.conf.d/51-alsa-softvol.conf"
if [ -f "$WP_CONFIG" ]; then
    success "WirePlumber soft-mixer config present"
else
    fail "WirePlumber config missing"
    ((ERRORS++))
fi

# Check 7: HDA.conf Lenovo support
echo ""
echo "Checking HDA.conf configuration..."
if grep -q "lenovo_legion" /usr/share/alsa/ucm2/HDA/HDA.conf 2>/dev/null; then
    success "HDA.conf has Lenovo support"
else
    fail "HDA.conf missing Lenovo support"
    ((ERRORS++))
fi

# Check 8: DKMS symlink
echo ""
echo "Checking DKMS symlink..."
BUILD_LINK="/lib/modules/$(uname -r)/build"
if [ -L "$BUILD_LINK" ]; then
    TARGET=$(readlink -f "$BUILD_LINK")
    if [ -d "$TARGET" ]; then
        success "DKMS symlink OK: $BUILD_LINK -> $TARGET"
    else
        fail "DKMS symlink broken (target doesn't exist)"
        ((ERRORS++))
    fi
else
    fail "DKMS symlink missing"
    ((ERRORS++))
fi

# Check 9: PipeWire running
echo ""
echo "Checking audio services..."
if systemctl --user is-active pipewire &> /dev/null; then
    success "PipeWire running"
else
    fail "PipeWire not running"
    ((ERRORS++))
fi

if systemctl --user is-active wireplumber &> /dev/null; then
    success "WirePlumber running"
else
    fail "WirePlumber not running"
    ((ERRORS++))
fi

# Summary
echo ""
echo "=============================================="
if [ $ERRORS -eq 0 ]; then
    success "All checks passed!"
    echo "=============================================="
    echo ""
    echo "Your audio setup is complete and verified."
    echo ""
    echo "Testing audio output..."
    echo ""
    read -p "Play test sound? [Y/n] " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Nn]$ ]]; then
        wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.5
        echo "Playing test sound at 50% volume..."
        speaker-test -c 2 -t wav -l 1 2>/dev/null || warning "speaker-test failed"
    fi
else
    fail "$ERRORS check(s) failed"
    echo "=============================================="
    echo ""
    echo "Please review the errors above and fix them."
    echo "You may need to re-run some configuration scripts."
fi

echo ""

