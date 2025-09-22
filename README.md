# Mc Kiosk Setup

This repository contains all scripts, configurations, and documentation for **Mc Kiosk**, a Raspberry Pi + VM based kiosk system designed for secure, fast, and plug-and-play deployment.

---

## Project Overview

Mc Kiosk is a **personalized kiosk OS** built for public use cases like fast-food ordering systems (e.g., McDontnald’s).
It is designed to be:

- **Fast:** Boots straight into the kiosk application
- **Secure:**
	- Restricted users (kiosk/manager separation)
	- Read-only root filesystem (optional, for Raspberry Pi)
	- AppArmor sandboxing for Chromium
	- Automatic security updates (unattended-upgrades)
	- Firewall (UFW)
	- Log rotation for kiosk and Chromium logs
	- Hardware watchdog (auto-reboot on hang, Raspberry Pi)
- **Manageable:**
	- Admin/manager/kiosk user separation for better control
	- Manager user with limited sudo for maintenance
	- Chromium watchdog (auto-restart browser if it crashes)
	- Local content caching (Squid proxy)
	- Scheduled daily reboot for reliability
- **Plug & Play:**
	- Scripts and `.deb` packages to make installation easy
	- Custom splash screen support (just add `/boot/splash.png`)
	- Minimal graphical environment (X11 + Openbox)
	- Kiosk user lockdown (no desktop escape, restricted keys)

---

## 📂 Repository Structure

```bash
.
├── scripts/           # Setup and configuration scripts
│   ├── setup-kiosk.sh # Main installation script for Raspberry Pi OS Lite
│   └── ...            # Future helper scripts
├── debian/            # Files for building .deb packages
├── docs/              # Documentation (setup guides, diagrams)
└── README.md          # This file
