# vaultrest
Encrypted, differential home-directory backups for Debian desktops using Restic.

## Features
- AES-256 encryption
- Deduplicated differential backups
- Podman + KVM aware excludes
- systemd automation
- Plain mounted disk storage

## Requirements
- restic
- mounted backup disk
- systemd

## Setup
1. Copy config/restic.env.example → /etc/restic/restic.env
2. Create password file:
   sudo install -m600 home.pass /etc/restic/home.pass
3. Initialize repo:
   restic init
4. Enable timer

## Restore
See docs/RESTORE.md
