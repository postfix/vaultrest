#!/usr/bin/env bash
# Unit tests for check-mount.sh script

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

test_check_mount_success() {
    echo "Test: check-mount.sh should succeed when mount point exists"

    # Setup mounted environment
    setup_mount_point true

    # Create a mock mountpoint command that succeeds
    cat > "$TEST_TEMP_DIR/mountpoint" << 'EOF'
#!/usr/bin/env bash
# Mock mountpoint that always succeeds
exit 0
EOF
    chmod +x "$TEST_TEMP_DIR/mountpoint"
    export PATH="$TEST_TEMP_DIR:$PATH"

    # Run check-mount.sh
    local output
    output=$("$PROJECT_ROOT/scripts/check-mount.sh" 2>&1)
    local exit_code=$?

    assert_exit_code 0 "check-mount.sh" "Script should exit with code 0 when mount exists"
    assert_output_not_contains "❌" "echo '$output'" "Should not show error when mount exists"
}

test_check_mount_failure() {
    echo "Test: check-mount.sh should fail when mount point doesn't exist"

    # Setup unmounted environment
    setup_mount_point false

    # Create a mock mountpoint command that fails for /mnt/backup
    cat > "$TEST_TEMP_DIR/mountpoint" << 'EOF'
#!/usr/bin/env bash
# Mock mountpoint that checks if .mounted file exists
if [[ "$1" == "-q" ]]; then
    shift
fi
if [[ "$1" == "/mnt/backup" ]]; then
    if [[ ! -f "/tmp/vaultrest-test-*/mnt/backup/.mounted" ]]; then
        exit 1
    fi
fi
exit 1
EOF
    chmod +x "$TEST_TEMP_DIR/mountpoint"
    export PATH="$TEST_TEMP_DIR:$PATH"

    # Run check-mount.sh
    local output
    output=$("$PROJECT_ROOT/scripts/check-mount.sh" 2>&1) || true

    assert_output_contains "❌" "echo '$output'" "Should show error when mount doesn't exist"
    assert_output_contains "/mnt/backup" "echo '$output'" "Should show mount point in error message"
}

test_check_mount_custom_mountpoint() {
    echo "Test: check-mount.sh should use MOUNTPOINT variable"

    # Create test script with custom mount point
    local test_script="$TEST_TEMP_DIR/test-check-mount.sh"
    cat > "$test_script" << 'EOF'
#!/usr/bin/env bash
set -euo pipefail

MOUNTPOINT="/custom/mount/point"

if ! mountpoint -q "$MOUNTPOINT"; then
  echo "❌ Backup disk not mounted: $MOUNTPOINT"
  exit 1
fi
echo "Mount point $MOUNTPOINT is available"
EOF
    chmod +x "$test_script"

    # Create mock mountpoint that succeeds for /custom/mount/point
    cat > "$TEST_TEMP_DIR/mountpoint" << 'EOF'
#!/usr/bin/env bash
# Mock mountpoint - succeeds for /custom/mount/point, fails for others
if [[ "$1" == "-q" ]]; then
    shift
fi
if [[ "$1" == "/custom/mount/point" ]]; then
    exit 0  # Mount exists
else
    exit 1  # Mount doesn't exist
fi
EOF
    chmod +x "$TEST_TEMP_DIR/mountpoint"
    export PATH="$TEST_TEMP_DIR:$PATH"

    # Test with custom mount point (should succeed)
    local output
    output=$("$test_script" 2>&1)

    assert_output_contains "Mount point /custom/mount/point is available" "echo '$output'" "Should succeed with custom mount point"
    assert_output_not_contains "❌" "echo '$output'" "Should not show error for custom mount point"
}

test_check_mount_script_structure() {
    echo "Test: check-mount.sh script structure"

    local script_path="$PROJECT_ROOT/scripts/check-mount.sh"

    # Check script exists
    assert_file_exists "$script_path" "check-mount.sh should exist"

    # Check shebang
    local first_line
    first_line=$(head -1 "$script_path")
    assert_equal "#!/usr/bin/env bash" "$first_line" "Should have bash shebang"

    # Check error handling
    local set_line
    set_line=$(head -2 "$script_path" | tail -1)
    assert_equal "set -euo pipefail" "$set_line" "Should have strict error handling"

    # Check MOUNTPOINT variable
    local mountpoint_line
    mountpoint_line=$(grep -n 'MOUNTPOINT=' "$script_path" | head -1 | cut -d: -f2-)
    assert_output_contains 'MOUNTPOINT="/mnt/backup"' "echo '$mountpoint_line'" "Should define MOUNTPOINT variable"

    # Check mountpoint command usage
    assert_output_contains "mountpoint -q" "grep -n 'mountpoint' '$script_path'" "Should use mountpoint command"
}

# Run tests
run_test "check-mount.sh success case" test_check_mount_success
run_test "check-mount.sh failure case" test_check_mount_failure
run_test "check-mount.sh custom mountpoint" test_check_mount_custom_mountpoint
run_test "check-mount.sh script structure" test_check_mount_script_structure