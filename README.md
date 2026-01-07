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

## Repository structure

```
vaultrest/
├── README.md              # Quick start + overview
├── INSTALL.md             # FULL installation & setup guide
├── RESTORE.md             # FULL restore & disaster recovery guide
├── SECURITY.md            # Threat model, key handling
├── LICENSE
│
├── config/
│   ├── excludes.txt
│   └── restic.env.example
│
├── scripts/
│   ├── backup.sh
│   ├── check-mount.sh
│   ├── prune.sh
│   └── restore.sh
│
├── systemd/
│   ├── restic-backup.service
│   └── restic-backup.timer
│
└── docs/
    └── OPERATIONS.md      # Advanced ops (disk loss, migration, audits)
```

## Quick Start

For installation instructions, see [INSTALL.md](docs/INSTALL.md).

For restore procedures, see [RESTORE.md](docs/RESTORE.md).

For security considerations, see [SECURITY.md](SECURITY.md).



