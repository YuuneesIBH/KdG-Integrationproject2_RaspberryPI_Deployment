#!/bin/bash
set -e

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
sudo deluser kiosk sudo || true
sudo usermod -s /usr/sbin/nologin root || true
sudo usermod -s /bin/bash kiosk
sudo chsh -s /bin/bash kiosk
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
if grep -q "Raspberry Pi" /proc/cpuinfo; then
  sudo apt install -y watchdog
  sudo cp $(dirname "$0")/kiosk-assets/watchdog.service /etc/systemd/system/watchdog.service
  sudo systemctl enable watchdog.service
fi

echo "[*] Setting up custom splash screen (if splash.png exists in /boot)..."
sudo apt install -y fbi
sudo cp $(dirname "$0")/kiosk-assets/splashscreen.service /etc/systemd/system/splashscreen.service
sudo raspi-config nonint do_boot_splash 0  # Disable default splash screen
if [ -f /boot/splash.png ]; then
  sudo systemctl enable splashscreen.service
fi

echo "[*] Setting up read-only root filesystem (optional, Raspberry Pi only)..."
if grep -q "Raspberry Pi" /proc/cpuinfo; then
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

echo "[*] Updating system..."
sudo apt update && sudo apt full-upgrade -y

echo "[*] Checking for desktop environment..."
if dpkg -l | grep -q "^ii  raspberrypi-ui-mods"; then
  echo "[*] Desktop environment detected. Skipping Openbox/X installation."
else
  echo "[*] Installing required packages for kiosk X session..."
  for pkg in xserver-xorg x11-xserver-utils xinit openbox unclutter; do
    if ! dpkg -l | grep -q "^ii  $pkg"; then
      sudo apt install --no-install-recommends -y $pkg
    fi
  done
fi

echo "[*] Checking for Chromium browser..."
if ! command -v chromium-browser >/dev/null && ! command -v chromium >/dev/null; then
  sudo apt install -y chromium-browser
else
  echo "[*] Chromium is already installed, skipping..."
fi

echo "[*] Creating kiosk user..."
if id "kiosk" &>/dev/null; then
  echo "User kiosk already exists, skipping..."
else
  sudo adduser --disabled-password --gecos "" kiosk
  sudo usermod -aG video,input,tty kiosk
  echo "kiosk:changeme" | sudo chpasswd
fi

echo "[*] Setting kiosk user to autologin on tty1..."
sudo mkdir -p /etc/systemd/system/getty@tty1.service.d
cat <<EOL | sudo tee /etc/systemd/system/getty@tty1.service.d/override.conf
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin kiosk --noclear %I $TERM
EOL
sudo systemctl daemon-reload
sudo systemctl restart getty@tty1

echo "[*] Disabling display manager to prevent GUI conflicts..."
if systemctl list-unit-files | grep -qE 'gdm3|lightdm|sddm|xdm'; then
  for dm in gdm3 lightdm sddm xdm; do
    if systemctl is-enabled $dm 2>/dev/null; then
      sudo systemctl disable $dm
      sudo systemctl stop $dm
    fi
  done
fi

echo "[*] Creating Openbox autostart for kiosk user..."
sudo -u kiosk mkdir -p /home/kiosk/.config/openbox
cat <<EOF | sudo tee /home/kiosk/.config/openbox/autostart >/dev/null
# Hide cursor after 0.5s
unclutter -idle 0.5 &

# Launch Chromium in kiosk mode
if command -v chromium-browser >/dev/null; then
  chromium-browser --noerrdialogs --disable-infobars --kiosk https://mc.mcdontalds.win &
elif command -v chromium >/dev/null; then
  chromium --noerrdialogs --disable-infobars --kiosk https://mc.mcdontalds.win &
fi

exec openbox-session >> /home/kiosk/.xsession-errors 2>&1
EOF
sudo chown -R kiosk:kiosk /home/kiosk/.config

echo "[*] Enabling autostart of X on tty1..."
sudo -u kiosk bash -c 'echo -e "\nif [ -z \$DISPLAY ] && [ \$(tty) == /dev/tty1 ]; then startx >> /home/kiosk/.xsession-errors 2>&1; fi" >> /home/kiosk/.bash_profile'

echo "[*] Setting up firewall..."
sudo ufw default deny incoming
sudo ufw allow ssh
sudo ufw --force enable

echo "[*] Installing and enabling AppArmor..."
if ! dpkg -l | grep -q "^ii  apparmor"; then
  sudo apt install --no-install-recommends -y apparmor apparmor-utils
fi
sudo systemctl enable apparmor
sudo systemctl start apparmor

echo "[*] Enabling SSH..."
sudo systemctl enable ssh
sudo systemctl start ssh

if [ $? -eq 0 ]; then
  echo "[*] Kiosk mode activated successfully. Rebooting machine..."
  sudo reboot
else
  echo "[ERROR] Kiosk mode failed to activate. Not rebooting."
fi