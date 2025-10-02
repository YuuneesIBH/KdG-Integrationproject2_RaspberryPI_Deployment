# Mc Kiosk (Raspberry Pi OS Standard 64-bit Ready)

This repository contains the setup script and assets for a secure, self-booting kiosk that launches a web app in Chromium kiosk mode on Raspberry Pi or a VM.

Key goals:
- Fast: boots straight into the app
- Secure: locked-down kiosk user, AppArmor, UFW, unattended upgrades, logrotate
- Reliable: watchdogs, daily reboot, splash screen, autologin-and-startx
- Flexible: supports Raspberry Pi OS Standard 64-bit and Lite; also works on Debian-like VMs

Note on brand usage: names and styling are placeholders for educational purposes. Replace with your own brand and domain.

---

## What the setup script does

The script `os_setup.sh` configures the device non-interactively:

Security and hardening
- Enables unattended security updates
- Installs UFW and enables a restrictive firewall (allows SSH)
- Installs AppArmor and applies a Chromium profile
- Sets up log rotation for kiosk logs

Users and login
- Creates two accounts: `kiosk` (no sudo) and `manager` (sudo)
- Autologins `kiosk` on tty1 via systemd getty override

GUI and session
- Installs minimal GUI components (Xorg, xinit, Openbox, unclutter)
- Creates an Openbox autostart that disables screen blanking and launches Chromium in kiosk mode
- Writes a `.xinitrc` to start `openbox-session`

Reliability
- Installs a Chromium watchdog systemd service
- Optionally installs a hardware watchdog on Raspberry Pi
- Schedules a daily reboot at 04:00

Cosmetics and optional features
- Supports a custom splash screen via `splashscreen.service` when `/boot/splash.png` exists
- Optionally enables a read-only root filesystem (Raspberry Pi only)
- Installs Squid proxy (optional caching)

Raspberry Pi specific
- Guards Raspberry Pi–only calls (e.g., `raspi-config`) so the script also runs on VMs

---

## Supported OS

- Raspberry Pi OS Standard 64-bit (Bookworm) — recommended
- Raspberry Pi OS Lite 64-bit — also supported; GUI packages are installed by the script
- Debian/Ubuntu VMs — supported for testing; Pi-only features are skipped

---

## Quick start

1) Copy this repo to the target device and run the setup script as root:

```bash
sudo ./os_setup.sh
```

2) After first boot, change default passwords:

```bash
sudo passwd kiosk
sudo passwd manager
```

3) Place your splash image (optional):

```bash
sudo cp splash.png /boot/splash.png
sudo systemctl enable splashscreen.service
```

4) Point Chromium to your app URL
- Edit `kiosk-assets/chromium_watchdog.sh` or update the URL in `~kiosk/.config/openbox/autostart` created by the script.

---

## How it launches the kiosk

The script:
- Creates a systemd override for `getty@tty1` to autologin the `kiosk` user
- Uses `~kiosk/.bash_profile` to run `startx` only on tty1
- Uses `~kiosk/.xinitrc` to start `openbox-session`
- Uses Openbox `autostart` to run Chromium with kiosk-safe flags

This approach works on both Standard and Lite images and avoids relying on a desktop display manager.

---

## Customizing Chromium

Chromium flags used (in Openbox autostart):
- `--kiosk --start-fullscreen --no-first-run --noerrdialogs --disable-infobars`
- `--incognito --disable-translate --overscroll-history-navigation=0`

You can also deploy Chromium JSON policies in `/etc/chromium/policies/managed/` to suppress updates, first-run, and metrics.

---

## Troubleshooting

- PAM authentication failure on `chsh`
  - The script uses `usermod -s /bin/bash kiosk` non-interactively. Ensure no plain `chsh` is present.
- Kiosk does not start X
  - Confirm `~kiosk/.bash_profile` contains the `startx` guard for tty1 and `~kiosk/.xinitrc` exists and is executable.
- Screen blanks or goes to sleep
  - Openbox `autostart` disables DPMS and blanking (`xset s off; -dpms; s noblank`).
- Chromium not found
  - The script installs Chromium if missing and supports both `chromium-browser` and `chromium` binary names.
- No network at boot
  - Consider adding a systemd wait-online dependency if your app requires immediate connectivity.

---

## Repository structure

```
.
├── os_setup.sh          # Main installation script
├── kiosk-assets/        # Service files and helpers used by the script
│   ├── chromium_watchdog.sh
│   ├── chromium-watchdog.service
│   ├── splashscreen.service
│   ├── remount-rootfs-ro.service
│   ├── 20auto-upgrades
│   ├── 50unattended-upgrades
│   └── ...
└── README.md
```

---

## Roadmap / Nice to have

- Systemd user session instead of `~/.bash_profile` for starting X (cleaner)
- OverlayFS/overlayroot for a fully read-only system with writable overlays
- On-screen keyboard for touch-only setups
- Network health checks and captive portal handling
- Centralized log shipping (e.g., journald remote or Fluent Bit)
