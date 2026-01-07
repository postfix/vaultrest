# Code Review: Issues and Bugs in vaultrest

## Executive Summary

This review identifies several critical issues, inconsistencies, and potential bugs in the vaultrest backup automation system. The most severe issues involve path inconsistencies between documentation and actual code, missing error handling, and security concerns.

## Critical Issues

### 1. **Path Inconsistency in Systemd Service** (HIGH SEVERITY)
**File**: `systemd/restic-backup.service:8`
**Issue**: Service references `/usr/local/bin/secure-backup.sh` but the actual script is `scripts/backup.sh`
**Impact**: Service will fail to start
**Fix**: Update service to reference correct script path or create symlink

### 2. **Missing Error Handling in Scripts** (MEDIUM SEVERITY)
**Files**: All scripts in `scripts/`
**Issue**: While scripts use `set -euo pipefail`, they lack specific error messages for common failure scenarios
**Impact**: Users get generic errors instead of actionable information
**Examples**:
- `backup.sh` doesn't check if `/etc/restic/restic.env` exists before sourcing
- `check-mount.sh` doesn't suggest remediation when mount fails
- `prune.sh` doesn't validate repository connectivity

### 3. **Documentation Inconsistencies** (MEDIUM SEVERITY)

#### 3.1 README vs Actual Files
**File**: `README.md:37-38`
**Issue**: README lists `vaultrest-backup.service` and `vaultrest-backup.timer` but actual files are `restic-backup.service` and `restic-backup.timer`
**Impact**: Users follow incorrect instructions

#### 3.2 Missing Documentation Files
**Files**: Referenced in README but missing:
- `SECURITY.md` - Threat model and key handling
- `docs/OPERATIONS.md` - Advanced operations
- `LICENSE` file exists but not in root (only in git history)

### 4. **Security Concerns** (MEDIUM SEVERITY)

#### 4.1 Password File Creation
**File**: `docs/INSTALL.md:23`
**Issue**: Uses `install -m 600 /dev/stdin` which is complex and error-prone
**Better Approach**: Provide simpler, more secure method

#### 4.2 Environment File Permissions
**Issue**: `INSTALL.md` doesn't mention setting permissions on `/etc/restic/restic.env`
**Risk**: Environment file could be world-readable
**Fix**: Add `sudo chmod 600 /etc/restic/restic.env`

### 5. **Script Issues**

#### 5.1 `backup.sh` - Hardcoded Path Assumptions
**File**: `scripts/backup.sh:5`
**Issue**: Assumes `/etc/restic/restic.env` exists without checking
**Risk**: Script fails with cryptic error

#### 5.2 `check-mount.sh` - Hardcoded Mount Point
**File**: `scripts/check-mount.sh:4`
**Issue**: Hardcoded `MOUNTPOINT="/mnt/backup"` should be configurable
**Better**: Read from environment or config file

#### 5.3 `restore.sh` - Limited Functionality
**File**: `scripts/restore.sh`
**Issue**: Only lists snapshots, doesn't provide actual restore functionality
**Expectation**: Should be a wrapper for common restore operations

### 6. **Configuration Issues**

#### 6.1 `excludes.txt` - Incomplete Patterns
**File**: `config/excludes.txt`
**Issues**:
- Missing common cache directories: `.npm/`, `.cargo/`, `.gradle/`
- No exclusion for Docker (common on Debian)
- Pattern `*.pyc` might not match `.pyc` files in subdirectories without `**/*.pyc`
- Missing `.tmp/`, `temp/` directories

#### 6.2 `restic.env.example` - No Comments
**File**: `config/restic.env.example`
**Issue**: No explanatory comments for users
**Fix**: Add comments explaining each variable

### 7. **Installation Guide Issues**

#### 7.1 Missing Steps in `INSTALL.md`
**Issues**:
- No step to set permissions on `/etc/restic/restic.env`
- No verification step after installation
- No instructions for testing the backup
- Missing `sudo` in some commands (line 20, 44)

#### 7.2 Incorrect Command in `INSTALL.md`
**File**: `docs/INSTALL.md:48`
**Issue**: `sudo cp systemd/*.service systemd/*.timer` uses wildcards incorrectly
**Better**: `sudo cp systemd/*.service systemd/*.timer /etc/systemd/system/`

### 8. **Restore Guide Issues**

#### 8.1 Syntax Errors in `RESTORE.md`
**File**: `docs/RESTORE.md:10-15`
**Issue**: Missing closing backticks in code blocks
**Lines 10-15**: Improperly nested code blocks

#### 8.2 Incomplete Instructions
**Issues**:
- No instructions for handling encrypted backups on new machine
- Missing `sudo` for mount commands
- No warning about overwriting existing files during restore

### 9. **Architectural Issues**

#### 9.1 No Logging Infrastructure
**Issue**: Scripts don't log to syslog or file
**Impact**: Difficult to debug failures
**Fix**: Add logging to `/var/log/vaultrest.log` or syslog

#### 9.2 No Monitoring/Alerting
**Issue**: No mechanism to alert on backup failures
**Risk**: Backups could fail silently for days/weeks

#### 9.3 Single Point of Failure
**Issue**: All scripts depend on `/etc/restic/restic.env`
**Better**: Fallback to checking environment variables directly

### 10. **Testing Gaps**

#### 10.1 No Test Scripts
**Issue**: No way to validate the setup without running actual backup
**Suggestion**: Create `test-backup.sh` with `--dry-run` flag

#### 10.2 No Integration Tests
**Issue**: No way to test the complete systemd → script → restic pipeline

## Recommendations by Priority

### PRIORITY 1 (Critical - Fix Immediately)
1. Fix systemd service path inconsistency
2. Correct README file name references
3. Fix RESTORE.md syntax errors

### PRIORITY 2 (High - Fix Soon)
1. Add error checking in scripts
2. Complete missing documentation (SECURITY.md, OPERATIONS.md)
3. Fix INSTALL.md command syntax
4. Add proper file permissions instructions

### PRIORITY 3 (Medium - Fix When Possible)
1. Make mount point configurable
2. Enhance excludes.txt patterns
3. Add logging infrastructure
4. Create test scripts
5. Add monitoring/alerting

### PRIORITY 4 (Low - Consider for Future)
1. Create more robust restore script
2. Add integration tests
3. Consider configuration management (Ansible/Puppet)
4. Add backup verification steps

## Specific Fixes Needed

### File: `systemd/restic-backup.service`
```ini
[Service]
Type=oneshot
ExecStart=/usr/local/bin/vaultrest-backup  # As referenced in INSTALL.md
# OR
ExecStart=/path/to/scripts/backup.sh  # Direct path
```

### File: `README.md`
- Update lines 37-38: Change `vaultrest-backup.service` to `restic-backup.service`
- Update lines 37-38: Change `vaultrest-backup.timer` to `restic-backup.timer`

### File: `scripts/backup.sh`
```bash
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Check if environment file exists
if [[ ! -f "/etc/restic/restic.env" ]]; then
    echo "❌ Environment file not found: /etc/restic/restic.env"
    exit 1
fi

source /etc/restic/restic.env

"$SCRIPT_DIR/check-mount.sh"

exec restic backup "$HOME" \
  --exclude-file "$SCRIPT_DIR/../config/excludes.txt" \
  --one-file-system \
  --tag home,debian13,kvm,podman
```

### File: `config/excludes.txt`
Add missing patterns:
```
# Additional caches
.npm/
.cargo/
.gradle/
.m2/

# Docker
.docker/

# Temporary files
.tmp/
temp/
tmp/

# Enhanced patterns
**/*.pyc
**/__pycache__/
```

## Conclusion

The vaultrest system has a solid foundation but suffers from inconsistencies between documentation and implementation, missing error handling, and incomplete configuration. Addressing these issues will make the system more reliable and user-friendly.

Most issues are fixable with minor changes to existing files. The critical path inconsistency in the systemd service must be addressed before the system can function correctly.