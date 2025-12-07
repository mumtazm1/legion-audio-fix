# Audio Fix Automation Scripts

These scripts automate the Lenovo Legion Pro 7i Gen 10 (16IAX10H) audio fix for Kubuntu/Ubuntu.

## Quick Start

If you're setting up from scratch, run the scripts in order:

```bash
cd /usr/src/linux-6.17.9/scripts-audio-fix

# Pre-reboot phase
./00-install-dependencies.sh
./01-install-firmware.sh
./02-download-kernel.sh      # Skip if kernel source already exists
./03-apply-patch.sh
./04-configure-kernel.sh
./05-compile-kernel.sh       # Takes 20-30 minutes
./06-install-kernel.sh
./07-setup-bootloader.sh     # Will prompt to reboot

# After rebooting into 6.17.9+ kernel
./08-configure-audio.sh
./09-verify.sh
```

## Script Overview

### Pre-Reboot Scripts (run before rebooting)

| Script | What it does | Time |
|--------|--------------|------|
| `00-install-dependencies.sh` | Install build tools (gcc, make, etc.) | ~1 min |
| `01-install-firmware.sh` | Clone fix repo, install AW88399 firmware | ~1 min |
| `02-download-kernel.sh` | Download and extract kernel 6.17.9 | ~5 min |
| `03-apply-patch.sh` | Apply audio patch to kernel source | ~10 sec |
| `04-configure-kernel.sh` | Configure kernel with audio modules | ~30 sec |
| `05-compile-kernel.sh` | Compile kernel (CPU intensive!) | 20-30 min |
| `06-install-kernel.sh` | Install kernel, rebuild NVIDIA if needed | ~5 min |
| `07-setup-bootloader.sh` | Generate initramfs, update GRUB | ~1 min |

### Post-Reboot Scripts (run after booting into new kernel)

| Script | What it does |
|--------|--------------|
| `08-configure-audio.sh` | Configure UCM2, WirePlumber, calibrate |
| `09-verify.sh` | Verify everything is working |

### Utility Scripts

| Script | When to use |
|--------|-------------|
| `recovery.sh` | If audio breaks after a system update |

## Features

- **Single sudo prompt**: Enter password once per script
- **Progress indicators**: Clear step-by-step output
- **Color-coded status**: Green (success), Red (error), Yellow (warning)
- **Error handling**: Scripts stop on errors with helpful messages
- **Prerequisites check**: Each script verifies requirements

## Recovery After System Updates

If audio stops working after a Kubuntu update, run:

```bash
./recovery.sh
```

This will:
1. Fix HDA.conf if it was overwritten
2. Verify WirePlumber config
3. Restart audio services
4. Reconfigure speaker profile

## Important Locations

| Item | Location |
|------|----------|
| Kernel source | `/usr/src/linux-6.17.9/` |
| Fix repository | `/usr/src/16iax10h-audio-fix/` |
| WirePlumber config | `~/.config/wireplumber/wireplumber.conf.d/` |
| HDA.conf | `/usr/share/alsa/ucm2/HDA/HDA.conf` |
| Firmware | `/lib/firmware/aw88399_acf.bin` |

## Troubleshooting

### "Wrong kernel" error
Boot into kernel 6.17.9+ from GRUB menu:
1. Reboot
2. Select "Advanced options for Ubuntu"
3. Choose "Ubuntu, with Linux 6.17.9+"

### NVIDIA driver not working
```bash
sudo dkms build nvidia/<version> -k 6.17.9+
sudo dkms install nvidia/<version> -k 6.17.9+
```

### Volume doesn't scale properly
Run `recovery.sh` or re-run `08-configure-audio.sh`

### Kernel panic on boot
- Ensure Secure Boot is disabled in BIOS
- Re-run `07-setup-bootloader.sh` to regenerate initramfs

## Credits

- **Lyapsus** - Primary engineer (kernel driver, codecs)
- **Nadim Kobeissi** - Investigation, debugging, documentation
- **Gergo K.** - Firmware extraction
- **Richard Garber** - Microphone fix

