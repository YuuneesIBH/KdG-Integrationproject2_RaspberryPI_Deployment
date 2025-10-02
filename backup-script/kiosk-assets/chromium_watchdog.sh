#!/bin/bash
# Watchdog script to restart Chromium if it crashes
while true; do
  if ! pgrep -x "chromium-browser" > /dev/null; then
    echo "[Watchdog] Chromium not running, restarting..."
    export DISPLAY=:0
    /usr/bin/chromium-browser --noerrdialogs --disable-infobars --kiosk https://www.youtube.com &
  fi
  sleep 10
  # Optionally, add more health checks here
  # e.g., check network connectivity, X server, etc.
done
