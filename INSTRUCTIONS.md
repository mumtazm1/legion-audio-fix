# Lenovo Legion Pro 7i Gen 10 (16IAX10H) Audio Fix Guide for Kubuntu/Ubuntu

This guide fixes the audio issues on the Legion Pro 7i Gen 10 running Kubuntu 25.10 (or any Ubuntu-based distro). The internal speakers use AW88399 amplifiers that aren't properly supported in the stock kernel, requiring a custom patched kernel.

## Confirmed Compatible Devices

- Lenovo Legion Pro 7i Gen 10 (16IAX10H)
- Lenovo Legion 5i (16IRX9)

If your laptop has a similar sound architecture, this fix may work for you too!

---

## Prerequisites

Install all required build dependencies:

```bash
sudo apt update
sudo apt install -y build-essential libncurses-dev bison flex libssl-dev libelf-dev bc dwarves git gawk
```

---

## Step 1: Install the AW88399 Firmware

Clone the fix repository and install the firmware:

```bash
cd ~/Downloads
git clone https://github.com/nadimkobeissi/16iax10h-linux-sound-saga.git
sudo cp -f ~/Downloads/16iax10h-linux-sound-saga/fix/firmware/aw88399_acf.bin /lib/firmware/aw88399_acf.bin
```

Verify the firmware was installed:

```bash
ls -la /lib/firmware/aw88399_acf.bin
```

---

## Step 2: Download and Extract Kernel Source

Download kernel 6.17.9 (or your preferred version from the repository):

```bash
cd ~/Downloads
wget https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.17.9.tar.xz
tar -xf linux-6.17.9.tar.xz
cd linux-6.17.9
```

---

## Step 3: Apply the Audio Patch

Copy and apply the patch:

```bash
cp ~/Downloads/16iax10h-linux-sound-saga/fix/patches/16iax10h-audio-linux-6.17.9.patch .
patch -p1 < 16iax10h-audio-linux-6.17.9.patch
```

The patch should apply successfully to 10 files without any errors.

---

## Step 4: Configure the Kernel

Copy your current kernel config as a base:

```bash
cp /boot/config-$(uname -r) .config
make olddefconfig
```

Enable the required audio modules:

```bash
scripts/config --module SND_HDA_SCODEC_AW88399
scripts/config --module SND_HDA_SCODEC_AW88399_I2C
scripts/config --module SND_SOC_AW88399
scripts/config --enable SND_SOC_SOF_INTEL_TOPLEVEL
scripts/config --module SND_SOC_SOF_INTEL_COMMON
scripts/config --module SND_SOC_SOF_INTEL_MTL
scripts/config --module SND_SOC_SOF_INTEL_LNL
```

Fix certificate configuration issues (Ubuntu-specific):

```bash
scripts/config --disable SYSTEM_TRUSTED_KEYS
scripts/config --disable SYSTEM_REVOCATION_KEYS
scripts/config --set-str SYSTEM_TRUSTED_KEYS ""
scripts/config --set-str SYSTEM_REVOCATION_KEYS ""
```

---

## Step 5: Compile and Install the Kernel

This will take 20-30 minutes on the Legion's 24-core CPU:

```bash
make -j24
make -j24 modules
sudo make -j24 modules_install
sudo make install
```

**Note:** On Ubuntu, `sudo make install` may fail with a DKMS error if you have NVIDIA drivers installed. This is because DKMS tries to auto-build NVIDIA for the new kernel before the build symlink is ready. If this happens, the kernel is still installed - just rebuild NVIDIA manually:

```bash
sudo dkms build nvidia/580.95.05 -k 6.17.9+
sudo dkms install nvidia/580.95.05 -k 6.17.9+
```

(Replace `580.95.05` and `6.17.9+` with your actual NVIDIA driver version and kernel version)

---

## Step 6: Generate initramfs and Update Bootloader

Generate the initial ramdisk for the new kernel (required to avoid kernel panic):

```bash
sudo update-initramfs -c -k 6.17.9+
```

Update GRUB to recognize the new kernel:

```bash
sudo update-grub
```

---

## Step 7: Disable Secure Boot

**Important:** You must disable Secure Boot in your BIOS/UEFI settings before booting the custom kernel, as it is not signed with trusted keys.

1. Reboot and enter BIOS (press F2 during boot on Lenovo)
2. Navigate to Security → Secure Boot
3. Disable Secure Boot
4. Save and exit

---

## Step 8: Reboot into the Patched Kernel

Reboot your system:

```bash
sudo reboot
```

After rebooting, verify you're running the correct kernel:

```bash
uname -a
```

---

## Step 9: Configure ALSA UCM2 (Ubuntu-Specific)

This step configures the audio routing and volume control. Ubuntu requires additional configuration compared to Arch Linux.

### 9.1: Copy UCM2 Configuration Files

```bash
sudo cp -f ~/Downloads/16iax10h-linux-sound-saga/fix/ucm2/HiFi-analog.conf /usr/share/alsa/ucm2/HDA/HiFi-analog.conf
sudo cp -f ~/Downloads/16iax10h-linux-sound-saga/fix/ucm2/HiFi-mic.conf /usr/share/alsa/ucm2/HDA/HiFi-mic.conf
```

### 9.2: Modify HDA.conf for Ubuntu

On Ubuntu, `alsaucm listcards` shows `HDA Intel PCH` instead of `LENOVO-83F5-...` like on Arch Linux. We need to modify the UCM configuration to recognize the Lenovo laptop.

Backup and replace the HDA.conf file:

```bash
sudo cp /usr/share/alsa/ucm2/HDA/HDA.conf /usr/share/alsa/ucm2/HDA/HDA.conf.bak

sudo tee /usr/share/alsa/ucm2/HDA/HDA.conf << 'EOF'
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
```

### 9.3: Configure WirePlumber for Software Volume Mixing

On Ubuntu, hardware volume control doesn't scale the actual speaker loudness properly. We need to enable software volume mixing in WirePlumber:

```bash
mkdir -p ~/.config/wireplumber/wireplumber.conf.d/

cat > ~/.config/wireplumber/wireplumber.conf.d/51-alsa-softvol.conf << 'EOF'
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
```

### 9.4: Apply UCM Configuration and Restart Audio

Identify your sound card (on Ubuntu it's usually card 1):

```bash
cat /proc/asound/cards
```

You should see `HDA Intel PCH` as card 1. Apply the UCM configuration:

```bash
alsaucm -c hw:1 reset
alsaucm -c hw:1 reload
systemctl --user restart pipewire pipewire-pulse wireplumber
```

### 9.5: Select Speaker Profile and Calibrate

Set the Speaker profile and calibrate the hardware mixer:

```bash
# Select the Speaker profile
pactl set-card-profile alsa_card.pci-0000_80_1f.3 "HiFi (HDMI1, HDMI2, HDMI3, HDMI4, Mic1, Speaker)"

# Set default output to Speaker
wpctl set-default $(wpctl status | grep "HDA Intel PCH Speaker" | grep -oP '^\s*\K\d+' | head -1)

# Calibrate hardware mixer (these must be at 100% for speakers to work properly)
amixer -c 1 sset Master 100%
amixer -c 1 sset Master unmute
amixer -c 1 sset Headphone 100%
amixer -c 1 sset Headphone unmute
amixer -c 1 sset Speaker 100%
amixer -c 1 sset Speaker unmute
```

> **Note:** The amixer commands are for speaker calibration, not for setting your volume. Keep them at 100%. Your actual volume is controlled by the KDE/system volume slider through software mixing.

---

## Step 10: Verify Everything Works

Test your audio setup:

```bash
# Check kernel version
uname -r  # Should show 6.17.9+

# Check NVIDIA driver (if applicable)
nvidia-smi  # Should show your GPU

# Check AW88399 modules are loaded
lsmod | grep aw88

# Check sound cards
cat /proc/asound/cards

# Test volume control
wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.5  # Set to 50%
speaker-test -c 2 -t wav  # Should play test sound
```

The KDE volume slider should now control the actual speaker loudness.

---

## Step 11: Enjoy Working Audio!

That's it! Your audio should now work correctly with proper volume control. This fix will persist across reboots.

**If audio stops working after a system update**, you may need to re-run Step 9.2 (HDA.conf modification) as system updates can overwrite `/usr/share/alsa/ucm2/HDA/HDA.conf`.

---

## Troubleshooting

### No sound at all
- Verify kernel version: `uname -r` should show `6.17.9+`
- Check if AW88399 modules are loaded: `lsmod | grep aw88`
- Check firmware exists: `ls /lib/firmware/aw88399_acf.bin`

### Sound works but volume doesn't scale (only muffles/unmuffles)
- Verify WirePlumber config exists: `cat ~/.config/wireplumber/wireplumber.conf.d/51-alsa-softvol.conf`
- Restart audio: `systemctl --user restart pipewire pipewire-pulse wireplumber`
- Re-run Step 9.5 to select Speaker profile and set default output

### NVIDIA driver not working after kernel install
- Rebuild DKMS: `sudo dkms build nvidia/<version> -k 6.17.9+ && sudo dkms install nvidia/<version> -k 6.17.9+`
- Check your NVIDIA version with: `dpkg -l | grep nvidia-dkms`

### Kernel panic on boot
- Boot into old kernel from GRUB menu
- Re-generate initramfs: `sudo update-initramfs -c -k 6.17.9+`
- Ensure Secure Boot is disabled in BIOS

### alsaucm shows "UCM is not supported for this HDA model"
- Re-run Step 9.2 to update HDA.conf with Lenovo support

---

## Maintenance After Kubuntu Updates

### What Could Break After System Updates

| Update Type | What Breaks | How to Fix |
|-------------|-------------|------------|
| **ALSA/UCM package update** | Overwrites `/usr/share/alsa/ucm2/HDA/HDA.conf` | Re-run Step 9.2 |
| **NVIDIA driver update** | Needs rebuild for custom kernel | `sudo dkms build nvidia/<new_version> -k 6.17.9+` |
| **New Ubuntu kernel installed** | Nothing breaks, but GRUB might default to new kernel | Select 6.17.9+ from GRUB, or set as default |
| **PipeWire/WirePlumber update** | Usually fine (config is in ~/.config/) | If volume breaks, restart services |

### Important Files to Keep

1. **Kernel source directory** - Keep `~/Downloads/linux-6.17.9/` (or move to `/usr/src/linux-6.17.9/`) - DKMS needs it to rebuild NVIDIA after driver updates

2. **The fix repository** - Keep `~/Downloads/16iax10h-linux-sound-saga/` for UCM files and patches if needed again

3. **Your WirePlumber config** - Located in `~/.config/wireplumber/` - survives system updates automatically

### Quick Recovery Commands

If audio breaks after an update, run these in order:

```bash
# 1. Check you're on the right kernel
uname -r  # Should show 6.17.9+

# 2. If HDA.conf was overwritten (alsaucm shows "UCM not supported")
# Re-run Step 9.2 from this guide

# 3. Restart audio services
systemctl --user restart pipewire pipewire-pulse wireplumber

# 4. Re-select Speaker profile
pactl set-card-profile alsa_card.pci-0000_80_1f.3 "HiFi (HDMI1, HDMI2, HDMI3, HDMI4, Mic1, Speaker)"

# 5. Recalibrate hardware mixer
amixer -c 1 sset Master 100% unmute
amixer -c 1 sset Speaker 100% unmute
```

### When to Rebuild the Kernel

You would need to rebuild/reinstall the kernel if:
- You want to upgrade to a newer kernel version (check the repo for new patches)
- The audio fix gets merged into mainline Linux (then you can use stock kernel!)

The repository maintainers will release new patches for future kernels until this fix is merged upstream.

---

## Credits

- **Lyapsus** - Primary engineer (95% of the work). Improved the kernel driver, wrote new kernel codecs and side-codecs.
- **Nadim Kobeissi** - Initial investigation, debugging, volume control solution, and documentation.
- **Gergo K.** - AW88399 firmware extraction instructions.
- **Richard Garber** - Internal microphone fix.

---

## Disclaimer

THE PROGRAM IS PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND, EITHER EXPRESSED OR IMPLIED, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE. THE ENTIRE RISK AS TO THE QUALITY AND PERFORMANCE OF THE PROGRAM IS WITH YOU.
