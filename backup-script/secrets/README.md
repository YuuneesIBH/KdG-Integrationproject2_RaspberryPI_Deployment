This directory is intentionally tracked (not gitignored) for development convenience.

Place your WireGuard configuration as `wg0.conf` here if you want the backup installer to pick it up automatically.

Warning:
- This repo currently allows committing secrets. Use with caution.
- For production, prefer provisioning `/etc/wireguard/wg0.conf` or `/boot/wg0.conf` and avoid storing secrets in VCS.
