echo "[*] Installing AppArmor profile for Chromium..."
sudo cp $(dirname "$0")/usr.bin.chromium-browser /etc/apparmor.d/usr.bin.chromium-browser
sudo apparmor_parser -r /etc/apparmor.d/usr.bin.chromium-browser
sudo aa-enforce /etc/apparmor.d/usr.bin.chromium-browser
#!/bin/bash
set -e

echo "[*] Updating system..."
sudo apt update && sudo apt full-upgrade -y

echo "[*] Installing required packages..."
sudo apt install --no-install-recommends -y \
  xserver-xorg x11-xserver-utils xinit openbox chromium-browser unclutter ufw

echo "[*] Creating kiosk user..."
if id "kiosk" &>/dev/null; then
    echo "User kiosk already exists, skipping..."
else
    sudo adduser --disabled-password --gecos "" kiosk
    sudo usermod -aG video,input kiosk
    echo "kiosk:changeme" | sudo chpasswd
fi

echo "[*] Setting kiosk user to autologin..."
sudo raspi-config nonint do_boot_behaviour B2 # Console Autologin as pi
sudo raspi-config nonint do_boot_behaviour B4 # Change to kiosk user
sudo raspi-config nonint do_change_user kiosk

echo "[*] Creating Openbox autostart for kiosk user..."
sudo -u kiosk mkdir -p /home/kiosk/.config/openbox
cat <<EOF | sudo tee /home/kiosk/.config/openbox/autostart >/dev/null
# Hide cursor after 0.5s
unclutter -idle 0.5 &

# Start Chromium in kiosk mode
chromium-browser --noerrdialogs --disable-infobars --kiosk http://localhost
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
