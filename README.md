# Mc Kiosk Setup

This repository contains all scripts, configurations, and documentation for **Mc Kiosk**, a Raspberry Pi + VM based kiosk system designed for secure, fast, and plug-and-play deployment.

---

## Project Overview

Mc Kiosk is a **personalized kiosk OS** built for public use cases like fast-food ordering systems (e.g., McDontnald’s).  
It is designed to be:

- **Fast:** Boots straight into the kiosk application
- **Secure:** Restricted users, read-only root filesystem (optional), and firewall
- **Manageable:** Admin/manager/kiosk user separation for better control
- **Plug & Play:** Scripts and `.deb` packages to make installation easy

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
