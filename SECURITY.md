# SECURITY.md

This document outlines the security model, threat considerations, and key handling procedures for vaultrest encrypted backups.

## Threat Model

### What vaultrest Protects Against

1. **Physical theft of backup media**
   - Backups are encrypted with AES-256
   - Without the password, data is inaccessible

2. **Unauthorized access to backup files**
   - Encryption prevents reading backup contents
   - File permissions restrict access to configuration

3. **Accidental deletion of backup data**
   - Retention policy preserves historical backups
   - Deduplication reduces storage but doesn't delete unique data

4. **File system corruption on backup media**
   - Restic uses content-addressable storage with checksums
   - `restic check` can verify repository integrity

### What vaultrest Does NOT Protect Against

1. **Password loss**
   - No password recovery mechanism
   - Backups are permanently inaccessible without password

2. **Backup media failure**
   - No built-in redundancy or RAID
   - Consider separate backup copies for critical data

3. **Ransomware on source system**
   - While backups are encrypted, they could be deleted if attacker gains appropriate access
   - Offline/air-gapped backups recommended for high-security scenarios

4. **Compromise during backup process**
   - If system is compromised during backup, malware could be included in backups
   - Regular system security updates are essential

## Key Handling

### Password Management

**Location**: `/etc/restic/home.pass`
**Permissions**: `600` (read/write owner only)
**Owner**: `root:root`

### Password Creation Best Practices

1. **Use a strong password**:
   - Minimum 20 characters
   - Mix of uppercase, lowercase, numbers, symbols
   - Avoid dictionary words and common patterns

2. **Store password securely**:
   - Primary copy: Password manager
   - Backup copy 1: Encrypted USB drive (offline)
   - Backup copy 2: Printed and stored in secure location (safe)

3. **Never**:
   - Store password in plaintext on the system being backed up
   - Email the password
   - Use the same password for other services

### Environment Configuration

**File**: `/etc/restic/restic.env`
**Permissions**: `600` (read/write owner only)
**Contents**:
```bash
RESTIC_REPOSITORY=/mnt/backup/restic-home
RESTIC_PASSWORD_FILE=/etc/restic/home.pass
RESTIC_CACHE_DIR=/var/cache/restic
```

### Security Considerations

1. **Mount Point Security**
   - Backup disk should be mounted with appropriate options
   - Consider `noexec,nosuid` mount options for backup partition
   - Regular filesystem permissions apply to mounted backup

2. **Systemd Service Security**
   - Service runs with reduced priority (`Nice=10`)
   - Runs as root (required for accessing all user files)
   - Consider creating dedicated backup user if appropriate

3. **Network Security** (if using remote repository)
   - Use SSH keys with passphrases for remote access
   - Consider VPN for remote backups
   - Regular rotation of SSH keys

## Encryption Details

### Algorithm: AES-256
- 256-bit key size
- CTR mode with HMAC-SHA-256 for authentication
- Implemented by Restic using Go's crypto libraries

### Key Derivation
- Password-based key derivation (scrypt)
- 65536 iterations (N parameter)
- 8 parallelization (r parameter)
- 1 block size (p parameter)

### Data Protection
- Each file encrypted separately
- Metadata encrypted
- Directory structure encrypted
- File names encrypted

## Audit and Monitoring

### Regular Security Checks

1. **Monthly**:
   - Verify file permissions: `ls -la /etc/restic/`
   - Check mount point security: `mount | grep /mnt/backup`
   - Review system logs: `journalctl -u restic-backup.service`

2. **Quarterly**:
   - Test restore from backup
   - Verify repository integrity: `restic check`
   - Review and update exclusion patterns

3. **Annually**:
   - Consider password rotation (requires re-encrypting repository)
   - Review threat model and security assumptions
   - Update to latest Restic version

### Incident Response

1. **Suspected compromise**:
   - Immediately disconnect backup media
   - Do NOT run backups from compromised system
   - Restore from known-good backup to clean system

2. **Password suspected compromised**:
   - Create new repository with new password
   - Migrate latest backup to new repository
   - Securely destroy old password

3. **Backup media lost/stolen**:
   - Assume data could be decrypted if password weak
   - Change password on other systems if reused
   - Consider data breach notification if sensitive data involved

## Best Practices

### For Home Users
1. Use strong, unique password
2. Store password backup offline
3. Test restore procedure annually
4. Keep system and Restic updated

### For Enterprise/Organization
1. Implement key management system
2. Regular backup integrity checks
3. Access controls on backup storage
4. Documented incident response plan
5. Regular security audits

### For High-Security Environments
1. Air-gapped backups
2. Multi-factor key storage
3. Regular penetration testing
4. Compliance with relevant standards (NIST, ISO 27001, etc.)

## Compliance Notes

- **GDPR**: Encrypted backups help with data protection requirements
- **HIPAA**: Encryption satisfies technical safeguard requirements
- **PCI DSS**: Encryption of backup data required for cardholder data
- **SOX**: Supports data integrity and availability requirements

## References

- [Restic Security Design](https://restic.readthedocs.io/en/stable/100_references.html#security)
- [NIST Password Guidelines](https://pages.nist.gov/800-63-3/sp800-63b.html)
- [AES Encryption Standard](https://csrc.nist.gov/publications/detail/fips/197/final)