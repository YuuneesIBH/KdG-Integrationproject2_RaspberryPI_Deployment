# Mc Kiosk (Raspberry Pi OS Standard 64-bit Ready)

This repository contains two ways to provision a secure, self‑booting kiosk that launches a web app in Chromium kiosk mode on Raspberry Pi or a VM:

- A Debian package you can build and install with apt (recommended for reproducible installs)
- A one‑shot backup script you can run directly on the device

Key goals:
- Fast: boots straight into the app
- Secure: locked-down kiosk user, AppArmor, UFW, unattended upgrades, logrotate
- Reliable: watchdogs, daily reboot, splash screen, autologin-and-startx
- Flexible: supports Raspberry Pi OS Standard 64-bit and Lite; also works on Debian-like VMs

Note on brand usage: names and styling are placeholders for educational purposes. Replace with your own brand and domain.

---

## What the setup does

Whether you use the .deb or the backup script, the device is configured non‑interactively and only reboots at the end (you trigger the reboot). The backup script lives under `backup-script/os_setup.sh`.

Security and hardening
- Enables unattended security updates
- Installs UFW and enables a restrictive firewall (allows SSH)
- Installs AppArmor and applies a Chromium profile
- Sets up log rotation for kiosk logs

Users and login
- Creates two accounts: `kiosk` (no sudo) and `manager` (sudo)
- Autologins `kiosk` on tty1 via a systemd getty override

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
- Guards Raspberry Pi–only calls (e.g., `raspi-config`) so the setup also runs on VMs

---

## Supported OS

- Raspberry Pi OS Standard 64-bit (Bookworm) — recommended
- Raspberry Pi OS Lite 64-bit — also supported; GUI packages are installed by the script
- Debian/Ubuntu VMs — supported for testing; Pi-only features are skipped

---

## Quick start

Two options that produce the same end state after one reboot:

Option A — Build and install the .deb (recommended)
- Build the package from the repo root (on the Pi): use standard Debian tools, then install the generated `mckiosk-base_*.deb` with apt. Systemd units are enabled with `--no-start`, so nothing is interrupted until you reboot.
- After installation, reboot once to activate autologin, X/Openbox, Chromium, watchdogs, and (if enabled) AppArmor enforcement.

Option B — Run the backup script
- `cd backup-script` and run `sudo ./os_setup.sh`. It performs the same configuration steps and reboots at the end.

After it comes up, change default passwords:
- `sudo passwd kiosk`
- `sudo passwd manager`

Optional splash: copy `splash.png` to `/boot/` and ensure `splashscreen.service` is enabled (the setup does this automatically if the file exists at install time).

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

  - The script uses `usermod -s /bin/bash kiosk` non-interactively. Ensure no plain `chsh` is present.
  - Confirm `~kiosk/.bash_profile` contains the `startx` guard for tty1 and `~kiosk/.xinitrc` exists and is executable.
  - Openbox `autostart` disables DPMS and blanking (`xset s off; -dpms; s noblank`).
  - The script installs Chromium if missing and supports both `chromium-browser` and `chromium` binary names.
  - Consider adding a systemd wait-online dependency if your app requires immediate connectivity.


## Repository structure
You can supply your VPN config in any of these locations (first found wins):

- `/etc/wireguard/wg0.conf` (preferred, chmod 600)
- `/boot/wg0.conf` (copied to `/etc/wireguard/wg0.conf` on first configure/boot)
- `backup-script/secrets/wg0.conf` (intentionally tracked for now)

An example file is installed at `/usr/share/mckiosk/wg0.conf.example`.

```
.
├── backup-script/
│   ├── os_setup.sh          # One‑shot installer (fallback path)
│   └── kiosk-assets/        # Service files and helpers used by both paths
│       ├── chromium_watchdog.sh
│       ├── chromium-watchdog.service
│       ├── splashscreen.service
│       ├── remount-rootfs-ro.service
│       ├── 20auto-upgrades
│       ├── 50unattended-upgrades
│       └── usr.bin.chromium-browser
├── debian/                  # Packaging for mckiosk-base (.deb)
└── README.md
```

About the .deb packaging
- `debian/rules` installs systemd units with `--no-start` so services are enabled but not started during install.
- `debian/mckiosk-base.postinst` performs user creation, autologin override, X/Openbox session files, enables services, sets a UFW baseline, and installs/enforces the Chromium AppArmor profile (enforcement deferred if the kernel isn’t AppArmor‑enabled yet—cmdline is amended to enable it on next boot).

---

## Roadmap / Nice to have

- Systemd user session instead of `~/.bash_profile` for starting X (cleaner)
- OverlayFS/overlayroot for a fully read-only system with writable overlays
- On-screen keyboard for touch-only setups
- Network health checks and captive portal handling
- Centralized log shipping (e.g., journald remote or Fluent Bit)
