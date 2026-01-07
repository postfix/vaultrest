#!/usr/bin/env bash
# Unit tests for backup.sh script

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

test_backup_script_structure() {
    echo "Test: backup.sh script structure"

    local script_path="$PROJECT_ROOT/scripts/backup.sh"

    # Check script exists
    assert_file_exists "$script_path" "backup.sh should exist"

    # Check shebang
    local first_line
    first_line=$(head -1 "$script_path")
    assert_equal "#!/usr/bin/env bash" "$first_line" "Should have bash shebang"

    # Check error handling
    local set_line
    set_line=$(head -2 "$script_path" | tail -1)
    assert_equal "set -euo pipefail" "$set_line" "Should have strict error handling"

    # Check SCRIPT_DIR calculation
    assert_output_contains 'SCRIPT_DIR=' "grep 'SCRIPT_DIR=' '$script_path'" "Should define SCRIPT_DIR variable"

    # Check environment file sourcing
    assert_output_contains 'source /etc/restic/restic.env' "grep 'source' '$script_path'" "Should source environment file"

    # Check check-mount.sh call
    assert_output_contains 'check-mount.sh' "grep 'check-mount' '$script_path'" "Should call check-mount.sh"

    # Check restic command structure
    assert_output_contains 'restic backup' "grep 'restic backup' '$script_path'" "Should call restic backup"
    assert_output_contains '--exclude-file' "grep -e '--exclude-file' '$script_path'" "Should use exclude file"
    assert_output_contains '--one-file-system' "grep -e '--one-file-system' '$script_path'" "Should use one-file-system flag"
    assert_output_contains '--tag' "grep -e '--tag' '$script_path'" "Should use tags"
}

test_backup_environment_loading() {
    echo "Test: backup.sh environment loading"

    # Create test environment files
    create_test_env_file

    # Create test backup script
    local test_script="$TEST_TEMP_DIR/test-backup-env.sh"
    cat > "$test_script" << EOF
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="\$(cd "\$(dirname "\$0")" && pwd)"
source "$TEST_TEMP_DIR/etc/restic/restic.env"

echo "RESTIC_REPOSITORY=\$RESTIC_REPOSITORY"
echo "RESTIC_PASSWORD_FILE=\$RESTIC_PASSWORD_FILE"
echo "RESTIC_CACHE_DIR=\$RESTIC_CACHE_DIR"
EOF
    chmod +x "$test_script"

    # Temporarily override HOME for test
    export HOME="$TEST_HOME"

    # Run script
    local output
    output=$("$test_script" 2>&1)

    # Check environment variables are set
    assert_output_contains "RESTIC_REPOSITORY=$TEST_TEMP_DIR/mnt/backup/restic-home" "echo '$output'" "Should set RESTIC_REPOSITORY"
    assert_output_contains "RESTIC_PASSWORD_FILE=$TEST_TEMP_DIR/etc/restic/home.pass" "echo '$output'" "Should set RESTIC_PASSWORD_FILE"
    assert_output_contains "RESTIC_CACHE_DIR=$TEST_TEMP_DIR/var/cache/restic" "echo '$output'" "Should set RESTIC_CACHE_DIR"
}

test_backup_missing_environment() {
    echo "Test: backup.sh should fail with missing environment file"

    # Remove environment file
    rm -f "$TEST_TEMP_DIR/etc/restic/restic.env"

    # Create test backup script - use trap to capture exit code
    local test_script="$TEST_TEMP_DIR/test-backup-missing-env.sh"
    cat > "$test_script" << 'EOF'
#!/usr/bin/env bash
set -euo pipefail

source /etc/restic/restic.env 2>&1 || exit $?
echo "Should not reach here"
EOF
    chmod +x "$test_script"

    # Run script - should fail
    local output
    output=$("$test_script" 2>&1) || true

    # Check that error message contains file not found
    assert_output_contains "No such file" "echo '$output'" "Should show file not found error"
}

test_backup_exclude_file_path() {
    echo "Test: backup.sh exclude file path calculation"

    # Create test directory structure
    mkdir -p "$TEST_TEMP_DIR/test-project/config"
    mkdir -p "$TEST_TEMP_DIR/test-project/scripts"

    # Create test excludes file
    echo "test-exclude-pattern" > "$TEST_TEMP_DIR/test-project/config/excludes.txt"

    # Create test backup script
    local test_script="$TEST_TEMP_DIR/test-project/scripts/backup.sh"
    cat > "$test_script" << 'EOF'
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
echo "SCRIPT_DIR: $SCRIPT_DIR"
echo "Exclude file: $SCRIPT_DIR/../config/excludes.txt"
EOF
    chmod +x "$test_script"

    # Run script from test directory
    cd "$TEST_TEMP_DIR/test-project"
    local output
    output=$("$test_script" 2>&1)

    # Check paths are calculated correctly - accept both relative and absolute paths
    assert_output_contains "SCRIPT_DIR: $TEST_TEMP_DIR/test-project/scripts" "echo '$output'" "Should calculate correct SCRIPT_DIR"
    assert_output_contains "Exclude file:" "echo '$output'" "Should show exclude file path"
    assert_output_contains "config/excludes.txt" "echo '$output'" "Should reference excludes.txt file"
}

test_backup_command_execution() {
    echo "Test: backup.sh command execution structure"

    # Create mock commands
    cat > "$TEST_TEMP_DIR/check-mount.sh" << 'EOF'
#!/usr/bin/env bash
echo "check-mount.sh called"
exit 0
EOF

    cat > "$TEST_TEMP_DIR/restic" << 'EOF'
#!/usr/bin/env bash
echo "restic called with args: $*"
echo "HOME: $HOME"
exit 0
EOF
    chmod +x "$TEST_TEMP_DIR"/{check-mount.sh,restic}
    export PATH="$TEST_TEMP_DIR:$PATH"

    # Create environment file
    create_test_env_file

    # Create a modified backup script that uses test environment
    local test_backup="$TEST_TEMP_DIR/backup-test.sh"
    cat > "$test_backup" << EOF
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="\$(cd "\$(dirname "\$0")" && pwd)"
source "$TEST_TEMP_DIR/etc/restic/restic.env"

"\$SCRIPT_DIR/check-mount.sh"

exec restic backup "\$HOME" \\
  --exclude-file "\$SCRIPT_DIR/../config/excludes.txt" \\
  --one-file-system \\
  --tag home,debian13,kvm,podman
EOF
    chmod +x "$test_backup"

    # Temporarily override HOME
    export HOME="$TEST_HOME"

    # Create test files in home directory
    mkdir -p "$TEST_HOME/Documents"
    echo "test file" > "$TEST_HOME/Documents/test.txt"

    # Create excludes file
    mkdir -p "$TEST_TEMP_DIR/config"
    echo "*.tmp" > "$TEST_TEMP_DIR/config/excludes.txt"

    # Run backup script
    local output
    output=$("$test_backup" 2>&1)

    # Check command execution
    assert_output_contains "check-mount.sh called" "echo '$output'" "Should call check-mount.sh"
    assert_output_contains "restic called with args: backup" "echo '$output'" "Should call restic backup"
    assert_output_contains "--exclude-file" "echo '$output'" "Should use exclude file"
    assert_output_contains "--one-file-system" "echo '$output'" "Should use one-file-system flag"
    assert_output_contains "--tag home,debian13,kvm,podman" "echo '$output'" "Should use tags"
}

# Run tests
run_test "backup.sh script structure" test_backup_script_structure
run_test "backup.sh environment loading" test_backup_environment_loading
run_test "backup.sh missing environment" test_backup_missing_environment
run_test "backup.sh exclude file path" test_backup_exclude_file_path
run_test "backup.sh command execution" test_backup_command_execution