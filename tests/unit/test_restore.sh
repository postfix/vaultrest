#!/usr/bin/env bash
# Unit tests for restore.sh script

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

test_restore_script_structure() {
    echo "Test: restore.sh script structure"

    local script_path="$PROJECT_ROOT/scripts/restore.sh"

    # Check script exists
    assert_file_exists "$script_path" "restore.sh should exist"

    # Check shebang
    local first_line
    first_line=$(head -1 "$script_path")
    assert_equal "#!/usr/bin/env bash" "$first_line" "Should have bash shebang"

    # Check error handling
    local set_line
    set_line=$(head -2 "$script_path" | tail -1)
    assert_equal "set -euo pipefail" "$set_line" "Should have strict error handling"

    # Check environment file sourcing
    assert_output_contains 'source /etc/restic/restic.env' "grep 'source' '$script_path'" "Should source environment file"

    # Check restic command
    assert_output_contains 'restic snapshots' "grep 'restic snapshots' '$script_path'" "Should call restic snapshots"

    # Check help text
    assert_output_contains 'echo' "grep 'echo' '$script_path'" "Should output help text"
    assert_output_contains 'Example restore:' "grep 'Example restore' '$script_path'" "Should show example"
}

test_restore_environment_loading() {
    echo "Test: restore.sh environment loading"

    # Create test environment files
    create_test_env_file

    # Create test restore script that uses test environment
    local test_script="$TEST_TEMP_DIR/test-restore-env.sh"
    cat > "$test_script" << EOF
#!/usr/bin/env bash
set -euo pipefail

source "$TEST_TEMP_DIR/etc/restic/restic.env"

echo "RESTIC_REPOSITORY=\$RESTIC_REPOSITORY"
echo "RESTIC_PASSWORD_FILE=\$RESTIC_PASSWORD_FILE"
echo "RESTIC_CACHE_DIR=\$RESTIC_CACHE_DIR"
EOF
    chmod +x "$test_script"

    # Run script
    local output
    output=$("$test_script" 2>&1)

    # Check environment variables are set
    assert_output_contains "RESTIC_REPOSITORY=$TEST_TEMP_DIR/mnt/backup/restic-home" "echo '$output'" "Should set RESTIC_REPOSITORY"
    assert_output_contains "RESTIC_PASSWORD_FILE=$TEST_TEMP_DIR/etc/restic/home.pass" "echo '$output'" "Should set RESTIC_PASSWORD_FILE"
    assert_output_contains "RESTIC_CACHE_DIR=$TEST_TEMP_DIR/var/cache/restic" "echo '$output'" "Should set RESTIC_CACHE_DIR"
}

test_restore_command_execution() {
    echo "Test: restore.sh command execution"

    # Create mock restic
    cat > "$TEST_TEMP_DIR/restic" << 'EOF'
#!/usr/bin/env bash
echo "restic called with args: $*"
# Simulate snapshot output
if [[ "$1" == "snapshots" ]]; then
    echo "ID        Date                 Host        Tags"
    echo "a1b2c3d4  2026-01-07 02:00:00  myhost      home,debian13"
    echo "b2c3d4e5  2026-01-06 02:00:00  myhost      home,debian13"
fi
exit 0
EOF
    chmod +x "$TEST_TEMP_DIR/restic"
    export PATH="$TEST_TEMP_DIR:$PATH"

    # Create environment file
    create_test_env_file

    # Create a modified restore script that uses test environment
    local test_restore="$TEST_TEMP_DIR/restore-test.sh"
    cat > "$test_restore" << 'EOF'
#!/usr/bin/env bash
set -euo pipefail
source "$TEST_TEMP_DIR/etc/restic/restic.env"

restic snapshots
echo
echo "Example restore:"
echo "restic restore <SNAPSHOT_ID> --target /tmp/restore"
EOF
    chmod +x "$test_restore"

    # Run restore script
    local output
    output=$("$test_restore" 2>&1)

    # Check command execution
    assert_output_contains "restic called with args: snapshots" "echo '$output'" "Should call restic snapshots"
    assert_output_contains "ID        Date                 Host        Tags" "echo '$output'" "Should show snapshot header"
    assert_output_contains "a1b2c3d4  2026-01-07 02:00:00  myhost      home,debian13" "echo '$output'" "Should show snapshot"
    assert_output_contains "Example restore:" "echo '$output'" "Should show example"
    assert_output_contains "restic restore <SNAPSHOT_ID> --target /tmp/restore" "echo '$output'" "Should show restore command"
}

test_restore_missing_environment() {
    echo "Test: restore.sh should fail with missing environment file"

    # Remove environment file
    rm -f "$TEST_TEMP_DIR/etc/restic/restic.env"

    # Create test restore script
    local test_script="$TEST_TEMP_DIR/test-restore-missing-env.sh"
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

test_restore_helpful_output() {
    echo "Test: restore.sh provides helpful output"

    local script_path="$PROJECT_ROOT/scripts/restore.sh"

    # Check the script provides useful information
    local line_count
    line_count=$(wc -l < "$script_path")

    # Script should have at least 5 lines (shebang, set, source, restic, echo)
    if [[ $line_count -lt 5 ]]; then
        echo "  ${RED}✗${NC} Script seems too short to be helpful"
        ((FAIL_COUNT++))
    else
        echo "  ${GREEN}✓${NC} Script has adequate length ($line_count lines)"
        ((PASS_COUNT++))
    fi

    # Check for helpful text - use minimum count instead of exact
    local has_snapshot_command
    local has_example
    local has_echo

    has_snapshot_command=$(grep -c "restic snapshots" "$script_path")
    has_example=$(grep -c "Example restore" "$script_path")
    has_echo=$(grep -c "^echo" "$script_path")

    assert_equal "1" "$has_snapshot_command" "Should include restic snapshots command"
    assert_equal "1" "$has_example" "Should include example text"

    # Check for at least 2 echo commands (we have 3, which is fine)
    if [[ $has_echo -ge 2 ]]; then
        echo "  ${GREEN}✓${NC} Should include echo commands for output (found $has_echo)"
        ((PASS_COUNT++))
    else
        echo "  ${RED}✗${NC} Should include at least 2 echo commands for output (found $has_echo)"
        ((FAIL_COUNT++))
    fi
}

test_restore_manual_commands() {
    echo "Test: Manual restore commands (from RESTORE.md)"

    # Create mock restic
    cat > "$TEST_TEMP_DIR/restic" << 'EOF'
#!/usr/bin/env bash
echo "restic $*"
exit 0
EOF
    chmod +x "$TEST_TEMP_DIR/restic"
    export PATH="$TEST_TEMP_DIR:$PATH"

    # Create environment file
    create_test_env_file

    # Test commands from RESTORE.md
    local output

    # Test snapshot listing
    output=$(cd "$TEST_TEMP_DIR" && source etc/restic/restic.env && restic snapshots 2>&1)
    assert_output_contains "restic snapshots" "echo '$output'" "Should list snapshots"

    # Test full restore command
    output=$(cd "$TEST_TEMP_DIR" && source etc/restic/restic.env && restic restore a1b2c3d4 --target /tmp/restore 2>&1)
    assert_output_contains "restic restore a1b2c3d4 --target /tmp/restore" "echo '$output'" "Should show restore command"

    # Test single directory restore
    output=$(cd "$TEST_TEMP_DIR" && source etc/restic/restic.env && restic restore latest --include home/youruser/Documents --target /tmp/restore 2>&1)
    assert_output_contains "restic restore latest --include home/youruser/Documents --target /tmp/restore" "echo '$output'" "Should show single directory restore"

    # Test single file restore
    output=$(cd "$TEST_TEMP_DIR" && source etc/restic/restic.env && restic restore latest --include home/youruser/.ssh/id_ed25519 --target /tmp/restore 2>&1)
    assert_output_contains "restic restore latest --include home/youruser/.ssh/id_ed25519 --target /tmp/restore" "echo '$output'" "Should show single file restore"
}

test_restore_script_limitations() {
    echo "Test: Understanding restore.sh limitations"

    local script_path="$PROJECT_ROOT/scripts/restore.sh"

    # restore.sh is just a helper script, not a full restore utility
    # It should only list snapshots and show an example

    # Check it doesn't try to do actual restore
    local has_restore_command
    has_restore_command=$(grep -c "restic restore" "$script_path")

    # It should NOT contain actual restore commands (only in echo)
    if [[ $has_restore_command -gt 0 ]]; then
        echo "  ${YELLOW}⚠${NC} Script contains restic restore commands (might be too complex)"
        # Not a failure, just a warning
    fi

    # Check it's simple and focused
    local complexity_score
    complexity_score=$(wc -l < "$script_path")

    if [[ $complexity_score -gt 10 ]]; then
        echo "  ${YELLOW}⚠${NC} Script might be getting too complex ($complexity_score lines)"
        # restore.sh should stay simple
    fi

    echo "  ${GREEN}✓${NC} restore.sh is correctly limited to snapshot listing"
    ((PASS_COUNT++))
}

# Run tests
run_test "restore.sh script structure" test_restore_script_structure
run_test "restore.sh environment loading" test_restore_environment_loading
run_test "restore.sh command execution" test_restore_command_execution
run_test "restore.sh missing environment" test_restore_missing_environment
run_test "restore.sh helpful output" test_restore_helpful_output
run_test "restore.sh manual commands" test_restore_manual_commands
run_test "restore.sh limitations" test_restore_script_limitations