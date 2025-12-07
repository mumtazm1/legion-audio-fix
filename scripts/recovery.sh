#!/bin/bash
# =============================================================================
# recovery.sh
# Quick recovery commands for when audio breaks after system updates
# =============================================================================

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
error() { echo -e "${RED}[ERROR]${NC} $1"; }
step() { echo -e "${BLUE}[$1/$2]${NC} $3"; }

echo ""
echo "=============================================="
echo "  Audio Recovery Script"
echo "=============================================="
echo ""

# Check kernel version first
KERNEL=$(uname -r)
if [[ "$KERNEL" != *"6.17.9"* ]]; then
    error "Wrong kernel! You are running: $KERNEL"
    echo ""
    echo "You need to boot into kernel 6.17.9+ first."
    echo ""
    echo "1. Reboot your computer"
    echo "2. In GRUB, select 'Advanced options for Ubuntu'"
    echo "3. Choose 'Ubuntu, with Linux 6.17.9+'"
    echo ""
    exit 1
fi

info "Kernel OK: $KERNEL"
echo ""

# Cache sudo credentials
info "This script requires sudo privileges."
sudo -v || { error "Failed to obtain sudo privileges"; exit 1; }

# Keep sudo alive in background
(while true; do sudo -v; sleep 50; done) &
SUDO_PID=$!
trap "kill $SUDO_PID 2>/dev/null" EXIT

TOTAL_STEPS=5

# Step 1: Check and fix HDA.conf if needed
step 1 $TOTAL_STEPS "Checking HDA.conf..."
if ! grep -q "lenovo_legion" /usr/share/alsa/ucm2/HDA/HDA.conf 2>/dev/null; then
    warning "HDA.conf was overwritten by system update!"
    info "Re-applying Lenovo support..."
    
    # Re-run the HDA.conf fix from 08-configure-audio.sh
    sudo tee /usr/share/alsa/ucm2/HDA/HDA.conf > /dev/null << 'EOF'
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
    success "HDA.conf restored"
else
    success "HDA.conf OK"
fi

# Step 2: Verify WirePlumber config
step 2 $TOTAL_STEPS "Checking WirePlumber config..."
WP_CONFIG="$HOME/.config/wireplumber/wireplumber.conf.d/51-alsa-softvol.conf"
if [ ! -f "$WP_CONFIG" ]; then
    warning "WirePlumber config missing, recreating..."
    mkdir -p "$(dirname $WP_CONFIG)"
    cat > "$WP_CONFIG" << 'EOF'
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
    success "WirePlumber config restored"
else
    success "WirePlumber config OK"
fi

# Step 3: Restart audio services
step 3 $TOTAL_STEPS "Restarting audio services..."
systemctl --user restart pipewire pipewire-pulse wireplumber
sleep 2
success "Audio services restarted"

# Step 4: Select speaker profile
step 4 $TOTAL_STEPS "Selecting speaker profile..."
pactl set-card-profile alsa_card.pci-0000_80_1f.3 "HiFi (HDMI1, HDMI2, HDMI3, HDMI4, Mic1, Speaker)" 2>/dev/null || warning "Could not set profile"

# Set default to speaker
SPEAKER_ID=$(wpctl status 2>/dev/null | grep "HDA Intel PCH Speaker" | grep -oP '^\s*\K\d+' | head -1 || echo "")
if [ -n "$SPEAKER_ID" ]; then
    wpctl set-default $SPEAKER_ID
    success "Default output set to Speaker"
else
    warning "Could not find Speaker - select manually in Sound settings"
fi

# Step 5: Recalibrate mixer
step 5 $TOTAL_STEPS "Recalibrating hardware mixer..."
PCH_CARD=$(cat /proc/asound/cards | grep "HDA Intel PCH" | grep -oP '^\s*\K\d+' || echo "1")
amixer -c $PCH_CARD sset Master 100% unmute 2>/dev/null || true
amixer -c $PCH_CARD sset Speaker 100% unmute 2>/dev/null || true
success "Hardware mixer calibrated"

echo ""
echo "=============================================="
success "Recovery complete!"
echo "=============================================="
echo ""
echo "Try playing some audio now."
echo "If it still doesn't work, run: ./09-verify.sh"
echo ""

