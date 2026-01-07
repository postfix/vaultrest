# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**vaultrest** is an encrypted, differential home-directory backup system for Debian desktops using Restic. It provides automated backups with deduplication, AES-256 encryption, and systemd scheduling.

## Architecture

The system consists of three main components:

1. **Configuration** (`config/`): Environment variables and exclusion patterns
2. **Scripts** (`scripts/`): Bash scripts for backup operations
3. **Automation** (`systemd/`): Systemd service and timer files

### Key Design Decisions

- **Plain mounted disk storage**: No cloud dependencies, uses local mounted disk at `/mnt/backup/restic-home`
- **Container-aware exclusions**: Automatically excludes Podman and KVM storage
- **Development-friendly**: Excludes common development artifacts (node_modules, __pycache__, build directories)
- **Security-focused**: Password file with strict permissions, encrypted backups

## Common Development Tasks

### Installation and Setup

```bash
# Install Restic dependency
sudo apt install restic

# Create required directories
sudo mkdir -p /etc/restic
sudo mkdir -p /var/cache/restic

# Copy and configure environment variables
cp config/restic.env.example /etc/restic/restic.env
# Edit /etc/restic/restic.env with your repository path and password file location

# Create password file with secure permissions
sudo touch /etc/restic/home.pass
sudo chmod 600 /etc/restic/home.pass
# Add your Restic password to this file

# Initialize Restic repository
source /etc/restic/restic.env
restic init
```

### Script Development

All scripts use strict error handling:
```bash
set -euo pipefail  # Exit on error, undefined variables, and pipe failures
```

Script execution order:
1. `check-mount.sh` - Verifies backup mount point is available
2. `backup.sh` - Performs the actual backup with exclusions
3. `prune.sh` - Manages retention policy (7 daily, 4 weekly, 6 monthly)

### Testing Scripts

```bash
# Test mount check
./scripts/check-mount.sh

# Test backup (dry run)
source /etc/restic/restic.env
restic backup "$HOME" --dry-run --exclude-file config/excludes.txt

# Test prune (dry run)
restic forget --dry-run --keep-daily 7 --keep-weekly 4 --keep-monthly 6
```

### Systemd Service Management

```bash
# Install systemd files
sudo cp systemd/restic-backup.service /etc/systemd/system/
sudo cp systemd/restic-backup.timer /etc/systemd/system/

# Note: The service references /usr/local/bin/secure-backup.sh but scripts are in scripts/
# You may need to adjust paths or create symlinks

# Enable and start the timer
sudo systemctl daemon-reload
sudo systemctl enable --now restic-backup.timer

# Check service status
sudo systemctl status restic-backup.timer
sudo journalctl -u restic-backup.service
```

## File Structure Notes

- **Inconsistency**: `systemd/restic-backup.service` references `/usr/local/bin/secure-backup.sh` but the actual script is `scripts/backup.sh`. This needs resolution.
- **Exclusions**: `config/excludes.txt` contains comprehensive patterns for system caches, temporary files, media, and development artifacts.
- **Environment**: `config/restic.env.example` must be copied to `/etc/restic/restic.env` and customized.

## Security Considerations

- Password file (`/etc/restic/home.pass`) must have `600` permissions
- Backup repository uses AES-256 encryption
- Systemd service runs with reduced priority (`Nice=10`) to minimize impact
- All scripts exit on errors to prevent partial backups

## Troubleshooting

1. **Mount point issues**: Check `check-mount.sh` and ensure `/mnt/backup` is mounted
2. **Permission errors**: Verify `/etc/restic/restic.env` and password file permissions
3. **Service failures**: Check journalctl logs: `sudo journalctl -u restic-backup.service`
4. **Backup size issues**: Review `config/excludes.txt` for missing patterns

## Documentation Status

The README.md references additional documentation files that don't yet exist:
- `INSTALL.md` - Full installation guide
- `RESTORE.md` - Disaster recovery guide
- `SECURITY.md` - Threat model and key handling
- `docs/OPERATIONS.md` - Advanced operations

These should be created to complete the documentation suite.