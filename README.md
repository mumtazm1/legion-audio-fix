# Lenovo Legion Audio Fix for Ubuntu/Kubuntu

Fix audio on Lenovo Legion Pro 7i Gen 10 (16IAX10H) and similar laptops running Ubuntu/Kubuntu.

## The Problem

The internal speakers use AW88399 amplifiers that aren't supported in stock Linux kernels. This requires compiling a custom patched kernel.

## Compatible Devices

- Lenovo Legion Pro 7i Gen 10 (16IAX10H)
- Lenovo Legion 5i (16IRX9)
- Other Lenovo laptops with similar AW88399 audio architecture

## What's Included

```
legion-audio-fix/
├── README.md           # This file
├── INSTRUCTIONS.md     # Complete step-by-step guide
└── scripts/            # Automation scripts
    ├── SCRIPTS.md      # Scripts documentation
    ├── 00-install-dependencies.sh
    ├── 01-install-firmware.sh
    ├── 02-download-kernel.sh
    ├── 03-apply-patch.sh
    ├── 04-configure-kernel.sh
    ├── 05-compile-kernel.sh
    ├── 06-install-kernel.sh
    ├── 07-setup-bootloader.sh
    ├── 08-configure-audio.sh
    ├── 09-verify.sh
    └── recovery.sh
```

## Quick Start

### Option 1: Use the Scripts (Recommended)

```bash
cd scripts/

# Pre-reboot phase (run in order)
./00-install-dependencies.sh
./01-install-firmware.sh
./02-download-kernel.sh
./03-apply-patch.sh
./04-configure-kernel.sh
./05-compile-kernel.sh    # Takes 20-30 minutes
./06-install-kernel.sh
./07-setup-bootloader.sh  # Will prompt to reboot

# After rebooting into kernel 6.17.9+
./08-configure-audio.sh
./09-verify.sh
```

### Option 2: Manual Installation

Follow [INSTRUCTIONS.md](INSTRUCTIONS.md) for detailed step-by-step commands.

## After System Updates

If audio stops working after a Kubuntu update, run:

```bash
./scripts/recovery.sh
```

## Ubuntu-Specific Notes

This guide includes Ubuntu-specific fixes not in the original Arch Linux guide:
- HDA.conf modification for Lenovo detection
- WirePlumber software volume mixing
- NVIDIA DKMS rebuild handling
- initramfs generation

## Credits

Based on the work from [16iax10h-linux-sound-saga](https://github.com/nadimkobeissi/16iax10h-linux-sound-saga):

- **Lyapsus** - Primary engineer (kernel driver, codecs)
- **Nadim Kobeissi** - Investigation, debugging, documentation
- **Gergo K.** - Firmware extraction
- **Richard Garber** - Microphone fix

## License

Scripts and documentation provided as-is. The kernel patches are subject to the Linux kernel's GPL license.

