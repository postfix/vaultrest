# RESTORE

This document explains how to restore data from an encrypted Restic backup.

---

## 1. Load environment

```bash
source /etc/restic/restic.env
```

## 2. List snapshots

```bash
restic snapshots
```

Example output:

```
ID        Date                 Tags
a1b2c3d4  2026-01-07 02:00     home,debian13
```

## 3. Restore full home directory
```bash
restic restore a1b2c3d4 --target /tmp/restore
```

Then copy files back:
```bash
cp -a /tmp/restore/home/youruser/* /home/youruser/
```
## 4. Restore single directory
```bash
restic restore latest \
  --include home/youruser/Documents \
  --target /tmp/restore
```

## 5. Restore single file
```bash
restic restore latest \
  --include home/youruser/.ssh/id_ed25519 \
  --target /tmp/restore
```
## 6. Browse backup (mount)
```bash
sudo mkdir /mnt/restic
restic mount /mnt/restic
```

Unmount when done:

```bash
fusermount -u /mnt/restic
```
## 7. Disaster recovery (new machine)

Install Restic

Copy password file

Mount backup disk

Set RESTIC_REPOSITORY

Run restic snapshots

Restore

No metadata or database required.

