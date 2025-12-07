#!/bin/bash
# =============================================================================
# 08-configure-audio.sh
# Configure UCM2, HDA.conf, WirePlumber, and calibrate audio
# Run this AFTER rebooting into the new kernel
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
FIX_DIR="/usr/src/16iax10h-audio-fix"
UCM_DIR="/usr/share/alsa/ucm2/HDA"
WIREPLUMBER_DIR="$HOME/.config/wireplumber/wireplumber.conf.d"

echo ""
echo "=============================================="
echo "  Configure Audio (Post-Reboot)"
echo "=============================================="
echo ""

# Verify we're on the correct kernel
CURRENT_KERNEL=$(uname -r)
if [[ "$CURRENT_KERNEL" != *"6.17.9"* ]]; then
    error "Wrong kernel! Expected 6.17.9+, got $CURRENT_KERNEL"
fi
info "Kernel verified: $CURRENT_KERNEL"

# Check fix repo exists
if [ ! -d "$FIX_DIR" ]; then
    error "Fix repository not found at $FIX_DIR"
fi

# Cache sudo credentials
info "This script requires sudo privileges."
sudo -v || error "Failed to obtain sudo privileges"

# Keep sudo alive in background
(while true; do sudo -v; sleep 50; done) &
SUDO_PID=$!
trap "kill $SUDO_PID 2>/dev/null" EXIT

TOTAL_STEPS=6

# Step 1: Copy UCM2 configuration files
step 1 $TOTAL_STEPS "Copying UCM2 configuration files..."
sudo cp -f "$FIX_DIR/fix/ucm2/HiFi-analog.conf" "$UCM_DIR/HiFi-analog.conf" || error "Failed to copy HiFi-analog.conf"
sudo cp -f "$FIX_DIR/fix/ucm2/HiFi-mic.conf" "$UCM_DIR/HiFi-mic.conf" || error "Failed to copy HiFi-mic.conf"
info "UCM2 files copied"

# Step 2: Modify HDA.conf for Ubuntu
step 2 $TOTAL_STEPS "Configuring HDA.conf for Ubuntu/Lenovo..."

# Backup original
if [ ! -f "$UCM_DIR/HDA.conf.bak" ]; then
    sudo cp "$UCM_DIR/HDA.conf" "$UCM_DIR/HDA.conf.bak"
    info "Original HDA.conf backed up"
fi

# Write the modified HDA.conf
sudo tee "$UCM_DIR/HDA.conf" > /dev/null << 'EOF'
Syntax 6

Define.Use ""
Define.Done ""

Define.AcpCardId "$${find-card:field=name,return=id,regex='^acp(|6[23x]|-pdm-mach)$'}"
Define.DeviceMic "Mic"

If.dualcodec {
	Condition {
		Type String
		Haystack "${CardLongName}"
		Needle "DualCodecs"
	}
	True {
		Define.Done y
		Define.AcpCardId ""
		Include.dual.File "/HDA/DualCodecs/DualCodecs.conf"
	}
}

# Lenovo Legion Pro 7i Gen 10 (16IAX10H) and similar laptops with AW88399 amplifiers
If.lenovo_legion {
	Condition {
		Type String
		Haystack "${CardComponents}"
		Needle "HDA:10ec0287,17aa"
	}
	True {
		Define.Use y
	}
}

If.acp {
	Condition {
		Type String
		Empty "${var:AcpCardId}"
	}
	False {
		Define.Use y
		Define.DeviceMic "Mic2"
	}
}

If.use {
	Condition {
		Type String
		Empty "${var:Use}"
	}
	False {
		Define.Done y

		SectionUseCase."HiFi" {
			File "/HDA/HiFi.conf"
			Comment "Play HiFi quality Music"
		}

		If.analog {
			Condition {
				Type ControlExists
				Control "name='Master Playback Switch'"
			}
			True {
				Include.init.File "/HDA/init.conf"

				FixedBootSequence [
					cset-new "name='Mic ACP LED Capture Switch' type=bool,count=1 off"
					exec "-/sbin/modprobe snd_ctl_led"
					sysw "-/class/sound/ctl-led/mic/card${CardNumber}/attach:Mic ACP LED Capture Switch"
					sysw "-/class/sound/ctl-led/mic/card${CardNumber}/detach:Capture Switch"
				]
			}
		}
	}
}

If.err {
	Condition {
		Type String
		Empty "${var:Done}"
	}
	True.Error "UCM is not supported for this HDA model (${CardLongName})"
}
EOF
info "HDA.conf configured with Lenovo support"

# Step 3: Configure WirePlumber for software volume
step 3 $TOTAL_STEPS "Configuring WirePlumber for software volume mixing..."
mkdir -p "$WIREPLUMBER_DIR"

cat > "$WIREPLUMBER_DIR/51-alsa-softvol.conf" << 'EOF'
monitor.alsa.rules = [
  {
    matches = [
      { device.name = "~alsa_card.pci-0000_80_1f.3*" }
    ]
    actions = {
      update-props = {
        api.alsa.soft-mixer = true
      }
    }
  }
]
EOF
info "WirePlumber configured for software volume"

# Step 4: Restart audio services
step 4 $TOTAL_STEPS "Restarting audio services..."
systemctl --user restart pipewire pipewire-pulse wireplumber
sleep 2
info "Audio services restarted"

# Step 5: Apply UCM and select speaker profile
step 5 $TOTAL_STEPS "Applying UCM configuration and selecting speaker profile..."

# Find the Intel PCH card number
PCH_CARD=$(cat /proc/asound/cards | grep "HDA Intel PCH" | grep -oP '^\s*\K\d+' || echo "1")
info "Intel PCH card detected as: $PCH_CARD"

# Apply UCM
alsaucm -c hw:$PCH_CARD reset 2>/dev/null || warning "UCM reset failed (may be OK)"
alsaucm -c hw:$PCH_CARD reload 2>/dev/null || warning "UCM reload failed (may be OK)"

# Select speaker profile
pactl set-card-profile alsa_card.pci-0000_80_1f.3 "HiFi (HDMI1, HDMI2, HDMI3, HDMI4, Mic1, Speaker)" 2>/dev/null || warning "Could not set card profile"

# Set default output to speaker
SPEAKER_ID=$(wpctl status 2>/dev/null | grep "HDA Intel PCH Speaker" | grep -oP '^\s*\K\d+' | head -1 || echo "")
if [ -n "$SPEAKER_ID" ]; then
    wpctl set-default $SPEAKER_ID
    info "Default output set to Speaker (ID: $SPEAKER_ID)"
else
    warning "Could not find Speaker sink - you may need to select it manually"
fi

# Step 6: Calibrate hardware mixer
step 6 $TOTAL_STEPS "Calibrating hardware mixer..."
amixer -c $PCH_CARD sset Master 100% unmute 2>/dev/null || warning "Could not set Master"
amixer -c $PCH_CARD sset Headphone 100% unmute 2>/dev/null || warning "Could not set Headphone"
amixer -c $PCH_CARD sset Speaker 100% unmute 2>/dev/null || warning "Could not set Speaker"
info "Hardware mixer calibrated to 100%"

echo ""
echo "=============================================="
success "Audio configuration complete!"
echo "=============================================="
echo ""
echo "Your audio should now work with proper volume control."
echo ""
echo "The KDE volume slider controls software volume."
echo "Hardware mixer is calibrated to 100% (don't change it)."
echo ""
echo "Next step: Run 09-verify.sh to confirm everything works"

