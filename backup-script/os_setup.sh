#!/bin/bash
# the one-shot installer script. This version can be run directly if deb packages are not desired.
# Usage: sudo ./os_setup.sh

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
	echo "manager:kiosk" | sudo chpasswd
	sudo usermod -aG sudo manager
fi

echo "[*] Creating kiosk user..."
if id "kiosk" &>/dev/null; then
	echo "User kiosk already exists, skipping..."
else
	sudo adduser --disabled-password --gecos "" kiosk
	sudo usermod -aG video,input,tty kiosk
	echo "kiosk:kiosk" | sudo chpasswd
fi

echo "[*] Locking down kiosk user environment..."
if id -nG kiosk 2>/dev/null | tr ' ' '\n' | grep -qx sudo; then
<<<<<<< HEAD:backup-script/os_setup.sh
	sudo deluser kiosk sudo || true
=======
  sudo deluser kiosk sudo || true
>>>>>>> 9b674c519d93f123df4f8053882da2ac522665b7:os_setup.sh
fi
sudo usermod -s /bin/bash kiosk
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
if command -v raspi-config >/dev/null 2>&1; then
<<<<<<< HEAD:backup-script/os_setup.sh
	sudo raspi-config nonint do_boot_splash 0 || true  
=======
  sudo raspi-config nonint do_boot_splash 0 || true  
>>>>>>> 9b674c519d93f123df4f8053882da2ac522665b7:os_setup.sh
fi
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

echo "[*] Updating system..."
sudo apt update && sudo apt full-upgrade -y

echo "[*] Ensuring required GUI packages for kiosk are installed..."
for pkg in xserver-xorg x11-xserver-utils xinit openbox unclutter ufw; do
	if ! dpkg -l | grep -q "^ii  $pkg"; then
		sudo apt install --no-install-recommends -y $pkg
	fi
done

echo "[*] Checking for Chromium browser..."
if ! command -v chromium-browser >/dev/null && ! command -v chromium >/dev/null; then
	sudo apt install -y chromium-browser
else
	echo "[*] Chromium is already installed, skipping..."
fi

echo "[*] Setting kiosk user to autologin on tty1..."
sudo mkdir -p /etc/systemd/system/getty@tty1.service.d
AGETTY_PATH=$(command -v agetty || echo /sbin/agetty)
cat <<EOL | sudo tee /etc/systemd/system/getty@tty1.service.d/override.conf
[Service]
ExecStart=
ExecStart=-${AGETTY_PATH} --autologin kiosk --noclear %I linux
EOL
sudo systemctl daemon-reload

echo "[*] Disabling display manager to prevent GUI conflicts..."
if systemctl list-unit-files | grep -qE 'gdm3|lightdm|sddm|xdm'; then
<<<<<<< HEAD:backup-script/os_setup.sh
	for dm in gdm3 lightdm sddm xdm; do
		if systemctl is-enabled $dm 2>/dev/null; then
			sudo systemctl disable $dm
		fi
	done
=======
  for dm in gdm3 lightdm sddm xdm; do
    if systemctl is-enabled $dm 2>/dev/null; then
      sudo systemctl disable $dm
    fi
  done
>>>>>>> 9b674c519d93f123df4f8053882da2ac522665b7:os_setup.sh
fi

echo "[*] Creating Openbox autostart for kiosk user..."
sudo -u kiosk mkdir -p /home/kiosk/.config/openbox
cat <<'EOF' | sudo tee /home/kiosk/.config/openbox/autostart >/dev/null
# Disable screen blanking and power management
xset s off
xset -dpms
xset s noblank

# Hide cursor after 0.5s
unclutter -idle 0.5 &

# Launch Chromium in kiosk mode
if command -v chromium-browser >/dev/null; then
	chromium-browser --no-first-run --noerrdialogs --disable-infobars --start-fullscreen --kiosk --incognito --disable-translate --overscroll-history-navigation=0 https://mc.mcdontalds.win &
elif command -v chromium >/dev/null; then
	chromium --no-first-run --noerrdialogs --disable-infobars --start-fullscreen --kiosk --incognito --disable-translate --overscroll-history-navigation=0 https://mc.mcdontalds.win &
fi
EOF
sudo chown -R kiosk:kiosk /home/kiosk/.config

if [ ! -f /home/kiosk/.xinitrc ]; then
	sudo -u kiosk bash -c 'cat > /home/kiosk/.xinitrc <<"EOF"
#!/bin/sh
exec openbox-session
EOF
chmod +x /home/kiosk/.xinitrc'
fi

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

if [ ! -e /sys/module/apparmor/parameters/enabled ] || ! cat /sys/module/apparmor/parameters/enabled 2>/dev/null | grep -qi "^Y\|enforce" ; then
<<<<<<< HEAD:backup-script/os_setup.sh
	echo "[*] AppArmor kernel support appears inactive; attempting to enable via cmdline..."
	CMDLINE_FILE=""
	if [ -f /boot/cmdline.txt ]; then
		CMDLINE_FILE=/boot/cmdline.txt
	elif [ -f /boot/firmware/cmdline.txt ]; then
		CMDLINE_FILE=/boot/firmware/cmdline.txt
	fi
	if [ -n "$CMDLINE_FILE" ]; then
		if ! grep -q "\bapparmor=1\b" "$CMDLINE_FILE"; then
			sudo sed -i '1 s/$/ apparmor=1 security=apparmor/' "$CMDLINE_FILE"
			echo "[*] Enabled AppArmor in $CMDLINE_FILE (will take effect after reboot)."
		fi
	else
		echo "[!] Could not find cmdline.txt to enable AppArmor automatically."
	fi
=======
  echo "[*] AppArmor kernel support appears inactive; attempting to enable via cmdline..."
  CMDLINE_FILE=""
  if [ -f /boot/cmdline.txt ]; then
    CMDLINE_FILE=/boot/cmdline.txt
  elif [ -f /boot/firmware/cmdline.txt ]; then
    CMDLINE_FILE=/boot/firmware/cmdline.txt
  fi
  if [ -n "$CMDLINE_FILE" ]; then
    if ! grep -q "\bapparmor=1\b" "$CMDLINE_FILE"; then
      sudo sed -i '1 s/$/ apparmor=1 security=apparmor/' "$CMDLINE_FILE"
      echo "[*] Enabled AppArmor in $CMDLINE_FILE (will take effect after reboot)."
    fi
  else
    echo "[!] Could not find cmdline.txt to enable AppArmor automatically."
  fi
>>>>>>> 9b674c519d93f123df4f8053882da2ac522665b7:os_setup.sh
fi

echo "[*] Installing Chromium AppArmor profile file..."
sudo cp $(dirname "$0")/kiosk-assets/usr.bin.chromium-browser /etc/apparmor.d/usr.bin.chromium-browser
if systemctl is-active --quiet apparmor && [ -e /sys/module/apparmor/parameters/enabled ] && cat /sys/module/apparmor/parameters/enabled 2>/dev/null | grep -qi "^Y\|enforce" ; then
<<<<<<< HEAD:backup-script/os_setup.sh
	echo "[*] AppArmor active; loading and enforcing Chromium profile..."
	sudo apparmor_parser -r /etc/apparmor.d/usr.bin.chromium-browser || true
	sudo aa-enforce /etc/apparmor.d/usr.bin.chromium-browser || true
else
	echo "[!] AppArmor not active yet; profile file installed and will be enforced after reboot."
=======
  echo "[*] AppArmor active; loading and enforcing Chromium profile..."
  sudo apparmor_parser -r /etc/apparmor.d/usr.bin.chromium-browser || true
  sudo aa-enforce /etc/apparmor.d/usr.bin.chromium-browser || true
else
  echo "[!] AppArmor not active yet; profile file installed and will be enforced after reboot."
>>>>>>> 9b674c519d93f123df4f8053882da2ac522665b7:os_setup.sh
fi

echo "[*] Enabling SSH..."
sudo systemctl enable ssh
sudo systemctl start ssh

if [ $? -eq 0 ]; then
	echo "[*] Kiosk mode activated successfully. Rebooting machine..."
	sudo reboot
else
	echo "[ERROR] Kiosk mode failed to activate. Not rebooting."
fi

