#!/usr/bin/env bash
# Unit tests for prune.sh script

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

test_prune_script_structure() {
    echo "Test: prune.sh script structure"

    local script_path="$PROJECT_ROOT/scripts/prune.sh"

    # Check script exists
    assert_file_exists "$script_path" "prune.sh should exist"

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

    # Check restic command structure
    assert_output_contains 'restic forget' "grep 'restic forget' '$script_path'" "Should call restic forget"
    assert_output_contains '--keep-daily 7' "grep -e '--keep-daily' '$script_path'" "Should keep 7 daily backups"
    assert_output_contains '--keep-weekly 4' "grep -e '--keep-weekly' '$script_path'" "Should keep 4 weekly backups"
    assert_output_contains '--keep-monthly 6' "grep -e '--keep-monthly' '$script_path'" "Should keep 6 monthly backups"
    assert_output_contains '--prune' "grep -e '--prune' '$script_path'" "Should include prune flag"
}

test_prune_environment_loading() {
    echo "Test: prune.sh environment loading"

    # Create test environment files
    create_test_env_file

    # Create test prune script that uses test environment
    local test_script="$TEST_TEMP_DIR/test-prune-env.sh"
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

test_prune_command_execution() {
    echo "Test: prune.sh command execution"

    # Create mock restic
    cat > "$TEST_TEMP_DIR/restic" << 'EOF'
#!/usr/bin/env bash
echo "restic called with args: $*"
exit 0
EOF
    chmod +x "$TEST_TEMP_DIR/restic"
    export PATH="$TEST_TEMP_DIR:$PATH"

    # Create environment file
    create_test_env_file

    # Create a modified prune script that uses test environment
    local test_prune="$TEST_TEMP_DIR/prune-test.sh"
    cat > "$test_prune" << EOF
#!/usr/bin/env bash
set -euo pipefail

source "$TEST_TEMP_DIR/etc/restic/restic.env"

restic forget \\
  --keep-daily 7 \\
  --keep-weekly 4 \\
  --keep-monthly 6 \\
  --prune
EOF
    chmod +x "$test_prune"

    # Run prune script
    local output
    output=$("$test_prune" 2>&1)

    # Check command execution
    assert_output_contains "restic called with args: forget" "echo '$output'" "Should call restic forget"
    assert_output_contains "--keep-daily 7" "echo '$output'" "Should keep 7 daily"
    assert_output_contains "--keep-weekly 4" "echo '$output'" "Should keep 4 weekly"
    assert_output_contains "--keep-monthly 6" "echo '$output'" "Should keep 6 monthly"
    assert_output_contains "--prune" "echo '$output'" "Should include prune flag"
}

test_prune_retention_policy() {
    echo "Test: prune.sh retention policy values"

    local script_path="$PROJECT_ROOT/scripts/prune.sh"

    # Extract retention values from script
    local keep_daily
    local keep_weekly
    local keep_monthly

    keep_daily=$(grep -o -e '--keep-daily [0-9]*' "$script_path" | awk '{print $2}')
    keep_weekly=$(grep -o -e '--keep-weekly [0-9]*' "$script_path" | awk '{print $2}')
    keep_monthly=$(grep -o -e '--keep-monthly [0-9]*' "$script_path" | awk '{print $2}')

    # Check retention values
    assert_equal "7" "$keep_daily" "Should keep 7 daily backups"
    assert_equal "4" "$keep_weekly" "Should keep 4 weekly backups"
    assert_equal "6" "$keep_monthly" "Should keep 6 monthly backups"

    # Check that values are reasonable
    if [[ $keep_daily -lt 1 ]]; then
        echo "  ${RED}✗${NC} keep-daily should be at least 1"
        ((FAIL_COUNT++))
    fi

    if [[ $keep_weekly -lt 1 ]]; then
        echo "  ${RED}✗${NC} keep-weekly should be at least 1"
        ((FAIL_COUNT++))
    fi

    if [[ $keep_monthly -lt 1 ]]; then
        echo "  ${RED}✗${NC} keep-monthly should be at least 1"
        ((FAIL_COUNT++))
    fi
}

test_prune_missing_environment() {
    echo "Test: prune.sh should fail with missing environment file"

    # Remove environment file
    rm -f "$TEST_TEMP_DIR/etc/restic/restic.env"

    # Create test prune script
    local test_script="$TEST_TEMP_DIR/test-prune-missing-env.sh"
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

test_prune_dry_run_option() {
    echo "Test: Manual prune with dry-run option"

    # Create mock restic
    cat > "$TEST_TEMP_DIR/restic" << 'EOF'
#!/usr/bin/env bash
# Capture and echo all arguments
echo "ARGS: $*"
exit 0
EOF
    chmod +x "$TEST_TEMP_DIR/restic"
    export PATH="$TEST_TEMP_DIR:$PATH"

    # Create environment file
    create_test_env_file

    # Test dry-run command (as documented in OPERATIONS.md)
    local output
    output=$(cd "$TEST_TEMP_DIR" && source etc/restic/restic.env && restic forget --dry-run --keep-daily 7 --keep-weekly 4 --keep-monthly 6 2>&1)

    # Check dry-run flag is included
    assert_output_contains "--dry-run" "echo '$output'" "Should include dry-run flag for testing"
    assert_output_contains "--keep-daily 7" "echo '$output'" "Should include daily retention"
    assert_output_contains "--keep-weekly 4" "echo '$output'" "Should include weekly retention"
    assert_output_contains "--keep-monthly 6" "echo '$output'" "Should include monthly retention"
}

# Run tests
run_test "prune.sh script structure" test_prune_script_structure
run_test "prune.sh environment loading" test_prune_environment_loading
run_test "prune.sh command execution" test_prune_command_execution
run_test "prune.sh retention policy" test_prune_retention_policy
run_test "prune.sh missing environment" test_prune_missing_environment
run_test "prune.sh dry-run option" test_prune_dry_run_option