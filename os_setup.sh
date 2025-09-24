echo "[*] Enabling automatic security updates..."
sudo apt install -y unattended-upgrades
sudo cp $(dirname "$0")/kiosk-assets/20auto-upgrades /etc/apt/apt.conf.d/20auto-upgrades
sudo cp $(dirname "$0")/kiosk-assets/50unattended-upgrades /etc/apt/apt.conf.d/50unattended-upgrades
sudo dpkg-reconfigure -f noninteractive unattended-upgrades

echo "[*] Setting up log rotation for kiosk logs..."
sudo cp $(dirname "$0")/kiosk-assets/kiosk_logrotate /etc/logrotate.d/kiosk

echo "[*] Creating manager user..."
if id "manager" &>/dev/null; then
  echo "User manager already exists, skipping..."
else
  sudo adduser --disabled-password --gecos "" manager
  echo "manager:changeme" | sudo chpasswd
  sudo usermod -aG sudo manager
fi

echo "[*] Locking down kiosk user environment..."
# Remove sudo from kiosk, restrict shell, lock down keys
sudo deluser kiosk sudo || true
sudo usermod -s /usr/sbin/nologin root || true
sudo usermod -s /bin/bash kiosk
sudo chsh -s /bin/bash kiosk
# Disable Ctrl+Alt+F1-F6, Alt+Tab, etc. (X11 keymap lockdown)
cat <<'EOK' | sudo tee /home/kiosk/.Xmodmap
remove control = Control_L Control_R
remove mod1 = Alt_L Alt_R
remove mod4 = Super_L Super_R
clear control
clear mod1
clear mod4
EOK
sudo chown kiosk:kiosk /home/kiosk/.Xmodmap

echo "[*] Setting up Chromium watchdog..."
sudo cp $(dirname "$0")/kiosk-assets/chromium_watchdog.sh /home/kiosk/chromium_watchdog.sh
sudo chmod +x /home/kiosk/chromium_watchdog.sh
sudo cp $(dirname "$0")/kiosk-assets/chromium-watchdog.service /etc/systemd/system/chromium-watchdog.service
sudo chown kiosk:kiosk /home/kiosk/chromium_watchdog.sh
sudo systemctl enable chromium-watchdog.service

echo "[*] Setting up hardware watchdog (Raspberry Pi only)..."
if [ "$IS_RPI" = true ]; then
  sudo apt install -y watchdog
  sudo cp $(dirname "$0")/kiosk-assets/watchdog.service /etc/systemd/system/watchdog.service
  sudo systemctl enable watchdog.service
fi

echo "[*] Setting up custom splash screen (if splash.png exists in /boot)..."
sudo apt install -y fbi
sudo cp $(dirname "$0")/kiosk-assets/splashscreen.service /etc/systemd/system/splashscreen.service
if [ -f /boot/splash.png ]; then
  sudo systemctl enable splashscreen.service
fi

echo "[*] Setting up read-only root filesystem (optional, Raspberry Pi only)..."
if [ "$IS_RPI" = true ]; then
  sudo cp $(dirname "$0")/kiosk-assets/remount-rootfs-ro.service /etc/systemd/system/remount-rootfs-ro.service
  sudo systemctl enable remount-rootfs-ro.service
fi

echo "[*] Setting up local content caching (optional)..."
sudo apt install -y squid
sudo systemctl enable squid

echo "[*] Setting up scheduled reboot for reliability..."
sudo bash -c 'echo "0 4 * * * root /sbin/reboot" > /etc/cron.d/kiosk-reboot'
echo "[*] Installing AppArmor profile for Chromium..."
sudo cp $(dirname "$0")/kiosk-assets/usr.bin.chromium-browser /etc/apparmor.d/usr.bin.chromium-browser
sudo apparmor_parser -r /etc/apparmor.d/usr.bin.chromium-browser
sudo aa-enforce /etc/apparmor.d/usr.bin.chromium-browser
#!/bin/bash
set -e

echo "Is this running on a Raspberry Pi OS (Lite) [y/N]? "
read -r IS_RPI
if [[ "$IS_RPI" =~ ^([yY][eE][sS]|[yY])$ ]]; then
  IS_RPI=true
else
  IS_RPI=false
fi

echo "[*] Updating system..."
sudo apt update && sudo apt full-upgrade -y

echo "[*] Installing required packages..."
if [ "$IS_RPI" = true ]; then
  sudo apt install --no-install-recommends -y xserver-xorg x11-xserver-utils xinit openbox chromium-browser unclutter ufw
else
  # Try to install chromium from apt, fallback to snap if not available
  if apt-cache show chromium 2>/dev/null | grep -q 'Package:'; then
    sudo apt install --no-install-recommends -y xserver-xorg x11-xserver-utils xinit openbox chromium unclutter ufw
  else
    sudo apt install --no-install-recommends -y xserver-xorg x11-xserver-utils xinit openbox unclutter ufw
    if ! command -v snap >/dev/null; then
      sudo apt install -y snapd
    fi
    sudo snap install chromium
  fi
fi

echo "[*] Creating kiosk user..."
if id "kiosk" &>/dev/null; then
    echo "User kiosk already exists, skipping..."
else
    sudo adduser --disabled-password --gecos "" kiosk
    sudo usermod -aG video,input kiosk
    echo "kiosk:changeme" | sudo chpasswd
fi

echo "[*] Setting kiosk user to autologin..."
if [ "$IS_RPI" = true ]; then
  sudo raspi-config nonint do_boot_behaviour B2 # Console Autologin as pi
  sudo raspi-config nonint do_boot_behaviour B4 # Change to kiosk user
  sudo raspi-config nonint do_change_user kiosk
else
  # Set up systemd autologin for kiosk user on tty1
  sudo mkdir -p /etc/systemd/system/getty@tty1.service.d
  cat <<EOL | sudo tee /etc/systemd/system/getty@tty1.service.d/override.conf
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin kiosk --noclear %I $TERM
EOL
  sudo systemctl daemon-reload
  sudo systemctl restart getty@tty1

  # Disable the display manager to prevent the regular GUI from starting
  if systemctl list-unit-files | grep -qE 'gdm3|lightdm|sddm|xdm'; then
    for dm in gdm3 lightdm sddm xdm; do
      if systemctl is-enabled $dm 2>/dev/null; then
        echo "[*] Disabling display manager: $dm"
        sudo systemctl disable $dm
        sudo systemctl stop $dm
      fi
    done
  fi
fi

echo "[*] Creating Openbox autostart for kiosk user..."
sudo -u kiosk mkdir -p /home/kiosk/.config/openbox
cat <<EOF | sudo tee /home/kiosk/.config/openbox/autostart >/dev/null
# Hide cursor after 0.5s
unclutter -idle 0.5 &

if [ "$IS_RPI" = true ]; then
  chromium-browser --noerrdialogs --disable-infobars --kiosk https://www.youtube.com
else
  if command -v chromium-browser >/dev/null; then
    chromium-browser --noerrdialogs --disable-infobars --kiosk https://www.youtube.com
  elif command -v chromium >/dev/null; then
    chromium --noerrdialogs --disable-infobars --kiosk https://www.youtube.com
  else
    snap run chromium --noerrdialogs --disable-infobars --kiosk https://www.youtube.com
  fi
fi
EOF
sudo chown -R kiosk:kiosk /home/kiosk/.config

echo "[*] Enabling autostart of X on tty1..."
sudo -u kiosk bash -c 'echo -e "\nif [ -z \$DISPLAY ] && [ \$(tty) == /dev/tty1 ]; then startx; fi" >> /home/kiosk/.bash_profile'

echo "[*] Setting up firewall..."
sudo ufw default deny incoming
echo "[*] Installing and enabling AppArmor..."
sudo apt install --no-install-recommends -y apparmor apparmor-utils
sudo systemctl enable apparmor
sudo systemctl start apparmor
sudo ufw allow ssh
sudo ufw --force enable

echo "[*] Enabling SSH..."
sudo systemctl enable ssh
sudo systemctl start ssh

echo "[*] Done!"
echo "Reboot now to start kiosk mode."
