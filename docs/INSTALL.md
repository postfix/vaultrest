# INSTALLation Guide

This guide describes how to install and configure an encrypted home-directory backup system using **Restic** on Debian 13 (Trixie).

---

## 1. Requirements

- **OS:** Debian 13
- **Hardware:** External/Mounted backup disk (e.g., `/mnt/backup`)
- **Software:** `systemd`, `restic`

### Install Restic
```bash
sudo apt update && sudo apt install restic -y
```

## 2. Create directories
sudo mkdir -p /etc/restic
sudo mkdir -p /var/cache/restic

## 3. Create password file (CRITICAL)
sudo touch /etc/restic/home.pass
sudo chmod 600 /etc/restic/home.pass
sudo nano /etc/restic/home.pass

Enter a strong password and store a copy offline.

## 4. Configure environment
sudo cp config/restic.env.example /etc/restic/restic.env
sudo chmod 600 /etc/restic/restic.env
sudo nano /etc/restic/restic.env


## Example:

RESTIC_REPOSITORY=/mnt/backup/restic-home
RESTIC_PASSWORD_FILE=/etc/restic/home.pass
RESTIC_CACHE_DIR=/var/cache/restic

## 5. Initialize repository (ONCE)
source /etc/restic/restic.env
restic init

## 6. Install scripts
sudo cp scripts/backup.sh /usr/local/bin/vaultrest-backup
sudo chmod +x /usr/local/bin/vaultrest-backup

## 7. Install systemd units
sudo cp systemd/restic-backup.service systemd/restic-backup.timer /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now restic-backup.timer

## 8. Test manually
vaultrest-backup


If this succeeds — installation is complete.
