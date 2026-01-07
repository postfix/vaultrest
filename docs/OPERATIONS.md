# OPERATIONS.md

Advanced operations, maintenance, and troubleshooting for vaultrest backup system.

## Table of Contents
1. [Disk Loss Recovery](#disk-loss-recovery)
2. [Migration to New Hardware](#migration-to-new-hardware)
3. [Backup Verification and Audits](#backup-verification-and-audits)
4. [Performance Tuning](#performance-tuning)
5. [Monitoring and Alerting](#monitoring-and-alerting)
6. [Retention Policy Management](#retention-policy-management)
7. [Troubleshooting](#troubleshooting)
8. [Advanced Restore Scenarios](#advanced-restore-scenarios)

## Disk Loss Recovery

### Scenario: Backup disk failed or lost

**Step 1: Assess the situation**
```bash
# Check if disk is detectable
lsblk
dmesg | grep -i sd
```

**Step 2: Replace hardware**
- Replace failed disk
- Partition and format new disk
- Update `/etc/fstab` if UUID changed

**Step 3: Recreate repository**
```bash
# Create new repository structure
sudo mkdir -p /mnt/backup/restic-home

# Reinitialize if starting fresh
source /etc/restic/restic.env
restic init
```

**Step 4: Resume backups**
- System will automatically resume on next scheduled run
- First backup will be full (no previous snapshots)

### Scenario: Partial data corruption

```bash
# Check repository integrity
source /etc/restic/restic.env
restic check

# If errors found, try rebuilding index
restic rebuild-index

# Check again
restic check
```

## Migration to New Hardware

### Option A: Move backup disk

1. **Shutdown old system**
2. **Physically move disk to new system**
3. **On new system**:
   ```bash
   # Install Restic
   sudo apt install restic

   # Create directories
   sudo mkdir -p /etc/restic
   sudo mkdir -p /var/cache/restic

   # Copy password file (from secure backup)
   sudo install -m 600 /dev/stdin /etc/restic/home.pass
   # Paste password

   # Create environment file
   sudo tee /etc/restic/restic.env << 'EOF'
   RESTIC_REPOSITORY=/mnt/backup/restic-home
   RESTIC_PASSWORD_FILE=/etc/restic/home.pass
   RESTIC_CACHE_DIR=/var/cache/restic
   EOF

   sudo chmod 600 /etc/restic/restic.env
   ```

4. **Test access**:
   ```bash
   source /etc/restic/restic.env
   restic snapshots
   ```

5. **Install vaultrest** (follow INSTALL.md from step 6)

### Option B: Copy repository to new disk

1. **On old system, ensure latest backup**:
   ```bash
   vaultrest-backup
   ```

2. **Copy repository** (using rsync):
   ```bash
   rsync -avP /mnt/backup/restic-home/ user@newserver:/mnt/backup/restic-home/
   ```

3. **On new system**, follow Option A steps

## Backup Verification and Audits

### Monthly Verification

```bash
# 1. List all snapshots
source /etc/restic/restic.env
restic snapshots

# 2. Check repository integrity
restic check

# 3. Verify latest backup contents
restic ls latest

# 4. Test restore of small directory
mkdir -p /tmp/restore-test
restic restore latest --include home/$(whoami)/.bashrc --target /tmp/restore-test
ls -la /tmp/restore-test/
rm -rf /tmp/restore-test
```

### Quarterly Audit

1. **Full restore test** (to separate location)
2. **Compare file counts** with source
3. **Verify encryption** (attempt access without password)
4. **Review logs** for any errors
5. **Update documentation** with findings

### Automated Verification Script

Create `/usr/local/bin/verify-backup`:
```bash
#!/usr/bin/env bash
set -euo pipefail

source /etc/restic/restic.env

echo "=== Backup Verification $(date) ==="
echo "1. Listing snapshots..."
restic snapshots

echo -e "\n2. Checking repository integrity..."
restic check

echo -e "\n3. Verifying latest snapshot..."
SNAPSHOT=$(restic snapshots --json latest | jq -r '.[0].id')
restic ls "$SNAPSHOT" | head -20

echo -e "\n=== Verification complete ==="
```

## Performance Tuning

### Repository Location Optimization

**Local disk** (fastest):
```bash
RESTIC_REPOSITORY=/mnt/backup/restic-home
```

**SSD vs HDD**:
- SSD: Faster backup/restore, more expensive
- HDD: Slower, more cost-effective for large backups

### Cache Configuration

**Default**: `/var/cache/restic`
**Alternative** (if `/var` is small):
```bash
RESTIC_CACHE_DIR=/home/$(whoami)/.cache/restic
```

**Clear cache** (if experiencing issues):
```bash
rm -rf /var/cache/restic/*
```

### Network Optimization (for remote repos)

**Bandwidth limiting**:
```bash
restic backup --limit-upload 5000 ...  # 5 MB/s
```

**Connection tuning**:
```bash
# Increase timeout for slow connections
RESTIC_CONNECT_TIMEOUT=300
```

### Exclusion Pattern Optimization

**Review excludes.txt**:
- Remove unnecessary patterns
- Add large directories not needed
- Consider excluding virtual machine disks separately

## Monitoring and Alerting

### Systemd Journal Monitoring

**Check recent runs**:
```bash
journalctl -u restic-backup.service --since "24 hours ago"
```

**Follow logs in real-time**:
```bash
journalctl -u restic-backup.service -f
```

### Success/Failure Detection

**Check exit status**:
```bash
systemctl status restic-backup.service
```

**Automated alert script** (`/usr/local/bin/check-backup`):
```bash
#!/usr/bin/env bash
set -euo pipefail

# Check last run
LAST_RUN=$(journalctl -u restic-backup.service -n 1 --no-pager | grep -o "code=exited, status=[0-9]*" | cut -d= -f3)

if [[ "$LAST_RUN" != "0" ]]; then
    echo "ALERT: Backup failed with exit code $LAST_RUN"
    # Add notification here (email, Slack, etc.)
    exit 1
else
    echo "OK: Last backup succeeded"
    exit 0
fi
```

### Cron-based Monitoring

Add to crontab:
```bash
# Daily backup status check
0 9 * * * /usr/local/bin/check-backup
```

### Disk Space Monitoring

**Check repository size**:
```bash
du -sh /mnt/backup/restic-home
```

**Set up alerts** (add to check-backup script):
```bash
USAGE=$(df /mnt/backup | awk 'NR==2 {print $5}' | sed 's/%//')
if [[ $USAGE -gt 90 ]]; then
    echo "ALERT: Backup disk >90% full"
fi
```

## Retention Policy Management

### Current Policy
- 7 daily backups
- 4 weekly backups
- 6 monthly backups

### View Current Snapshots

```bash
source /etc/restic/restic.env

# List all snapshots with dates
restic snapshots

# Show what would be removed
restic forget --dry-run --keep-daily 7 --keep-weekly 4 --keep-monthly 6
```

### Modify Retention Policy

**Edit prune.sh**:
```bash
# Change retention values
restic forget \
  --keep-daily 14 \      # 14 days instead of 7
  --keep-weekly 8 \      # 8 weeks instead of 4
  --keep-monthly 12 \    # 12 months instead of 6
  --prune
```

**Considerations**:
- More retention = more disk space
- Balance between recovery points and storage
- Legal/compliance requirements may dictate retention

### Manual Cleanup

**Remove specific snapshot**:
```bash
restic forget SNAPSHOT_ID --prune
```

**Remove by tag**:
```bash
restic forget --tag test --prune
```

**Remove older than date**:
```bash
restic forget --keep-within 30d --prune  # Keep last 30 days only
```

## Troubleshooting

### Common Issues

**1. "password file not found"**
```bash
sudo chmod 600 /etc/restic/home.pass
sudo chown root:root /etc/restic/home.pass
```

**2. "repository not found"**
```bash
# Check mount
mountpoint -q /mnt/backup || echo "Not mounted"

# Check repository path
ls -la /mnt/backup/restic-home/
```

**3. "permission denied"**
```bash
# Check permissions
ls -la /etc/restic/
sudo chmod 600 /etc/restic/*
```

**4. Backup too slow**
```bash
# Check system load during backup
iotop
# Consider adding --limit-upload to backup.sh
```

**5. Disk full**
```bash
# Check space
df -h /mnt/backup

# Remove old snapshots
restic forget --keep-daily 3 --prune  # Emergency reduction
```

### Debug Mode

**Run backup manually with verbose output**:
```bash
source /etc/restic/restic.env
restic backup "$HOME" \
  --exclude-file config/excludes.txt \
  --one-file-system \
  --tag home,debian13 \
  --verbose=2
```

**Check mount script**:
```bash
bash -x scripts/check-mount.sh
```

### Log Analysis

**Common error patterns**:
```bash
journalctl -u restic-backup.service | grep -i "error\|fail\|warning"
```

**Timing information**:
```bash
journalctl -u restic-backup.service --since "yesterday" | grep "Backup completed"
```

## Advanced Restore Scenarios

### Point-in-Time Recovery

**Find snapshot by date**:
```bash
restic snapshots --path /home/user/Documents
restic restore SNAPSHOT_ID --include /home/user/Documents --target /tmp/restore
```

### Cross-Platform Restore

**From Linux to different Linux**:
- Same architecture recommended
- File permissions preserved
- User IDs may need adjustment

**Partial restore to different location**:
```bash
restic restore latest --include /home/user/Projects --target /new/location
```

### Database Backup Integration

**For MySQL/MariaDB**:
```bash
# Dump database before backup
mysqldump --all-databases > /home/user/db-backup.sql
# Ensure /home/user/db-backup.sql is NOT in excludes.txt
```

**For PostgreSQL**:
```bash
pg_dumpall > /home/user/pg-backup.sql
```

### Application-Specific Restores

**Web server**:
```bash
restic restore latest --include /var/www --target /tmp/restore
```

**Configuration files**:
```bash
restic restore latest --include /etc --target /tmp/restore
```

**User data**:
```bash
restic restore latest --include /home --target /tmp/restore
```

## Maintenance Schedule

### Daily
- Check backup completed (systemd status)
- Review logs for errors

### Weekly
- Verify disk space
- Check repository integrity (`restic check`)

### Monthly
- Test restore of sample files
- Review and update exclusion patterns
- Update Restic if new version available

### Quarterly
- Full restore test
- Security audit
- Documentation review

### Annually
- Password rotation consideration
- Hardware health check
- Disaster recovery drill