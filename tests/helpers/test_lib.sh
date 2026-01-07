#!/usr/bin/env bash
# Test library for vaultrest backup system tests

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Test counters
TEST_COUNT=0
PASS_COUNT=0
FAIL_COUNT=0
SKIP_COUNT=0

# Test states
TEST_START_TIME=0
TEST_SUITE_NAME=""

# Initialize test environment
init_test_env() {
    export TEST_MODE=true
    export TEST_TEMP_DIR=$(mktemp -d /tmp/vaultrest-test-XXXXXX)

    # Create test directories
    mkdir -p "$TEST_TEMP_DIR"/{etc/restic,var/cache/restic,mnt/backup,home/testuser}

    # Set up test home directory
    export TEST_HOME="$TEST_TEMP_DIR/home/testuser"
    export ORIGINAL_HOME="$HOME"

    echo -e "${BLUE}Test environment initialized: $TEST_TEMP_DIR${NC}"
}

# Clean up test environment
cleanup_test_env() {
    if [[ -d "$TEST_TEMP_DIR" ]]; then
        rm -rf "$TEST_TEMP_DIR"
        echo -e "${BLUE}Test environment cleaned up${NC}"
    fi
}

# Start test suite
start_test_suite() {
    TEST_SUITE_NAME="$1"
    echo -e "\n${BLUE}=== Starting test suite: $TEST_SUITE_NAME ===${NC}"
    TEST_START_TIME=$(date +%s)
}

# End test suite
end_test_suite() {
    local end_time=$(date +%s)
    local duration=$((end_time - TEST_START_TIME))

    echo -e "\n${BLUE}=== Test suite complete: $TEST_SUITE_NAME ===${NC}"
    echo -e "Duration: ${duration}s"
    echo -e "Tests run: $TEST_COUNT"
    echo -e "${GREEN}Passed: $PASS_COUNT${NC}"
    echo -e "${RED}Failed: $FAIL_COUNT${NC}"
    echo -e "${YELLOW}Skipped: $SKIP_COUNT${NC}"

    if [[ $FAIL_COUNT -gt 0 ]]; then
        return 1
    fi
    return 0
}

# Assertion functions
assert_equal() {
    local expected="$1"
    local actual="$2"
    local message="${3:-}"

    ((TEST_COUNT++))

    if [[ "$expected" == "$actual" ]]; then
        echo -e "  ${GREEN}✓${NC} $message"
        ((PASS_COUNT++))
        return 0
    else
        echo -e "  ${RED}✗${NC} $message"
        echo -e "    Expected: '$expected'"
        echo -e "    Actual:   '$actual'"
        ((FAIL_COUNT++))
        return 1
    fi
}

assert_not_equal() {
    local unexpected="$1"
    local actual="$2"
    local message="${3:-}"

    ((TEST_COUNT++))

    if [[ "$unexpected" != "$actual" ]]; then
        echo -e "  ${GREEN}✓${NC} $message"
        ((PASS_COUNT++))
        return 0
    else
        echo -e "  ${RED}✗${NC} $message"
        echo -e "    Should not be: '$unexpected'"
        ((FAIL_COUNT++))
        return 1
    fi
}

assert_success() {
    local command="$1"
    local message="${2:-Command should succeed}"

    ((TEST_COUNT++))

    if eval "$command" >/dev/null 2>&1; then
        echo -e "  ${GREEN}✓${NC} $message"
        ((PASS_COUNT++))
        return 0
    else
        echo -e "  ${RED}✗${NC} $message"
        echo -e "    Command: $command"
        ((FAIL_COUNT++))
        return 1
    fi
}

assert_failure() {
    local command="$1"
    local message="${2:-Command should fail}"

    ((TEST_COUNT++))

    if ! eval "$command" >/dev/null 2>&1; then
        echo -e "  ${GREEN}✓${NC} $message"
        ((PASS_COUNT++))
        return 0
    else
        echo -e "  ${RED}✗${NC} $message"
        echo -e "    Command: $command"
        ((FAIL_COUNT++))
        return 1
    fi
}

assert_file_exists() {
    local file="$1"
    local message="${2:-File should exist}"

    ((TEST_COUNT++))

    if [[ -f "$file" ]]; then
        echo -e "  ${GREEN}✓${NC} $message"
        ((PASS_COUNT++))
        return 0
    else
        echo -e "  ${RED}✗${NC} $message"
        echo -e "    File: $file"
        ((FAIL_COUNT++))
        return 1
    fi
}

assert_file_not_exists() {
    local file="$1"
    local message="${2:-File should not exist}"

    ((TEST_COUNT++))

    if [[ ! -f "$file" ]]; then
        echo -e "  ${GREEN}✓${NC} $message"
        ((PASS_COUNT++))
        return 0
    else
        echo -e "  ${RED}✗${NC} $message"
        echo -e "    File: $file"
        ((FAIL_COUNT++))
        return 1
    fi
}

assert_directory_exists() {
    local dir="$1"
    local message="${2:-Directory should exist}"

    ((TEST_COUNT++))

    if [[ -d "$dir" ]]; then
        echo -e "  ${GREEN}✓${NC} $message"
        ((PASS_COUNT++))
        return 0
    else
        echo -e "  ${RED}✗${NC} $message"
        echo -e "    Directory: $dir"
        ((FAIL_COUNT++))
        return 1
    fi
}

assert_exit_code() {
    local expected_code="$1"
    local command="$2"
    local message="${3:-}"

    ((TEST_COUNT++))

    eval "$command" >/dev/null 2>&1
    local actual_code=$?

    if [[ $actual_code -eq $expected_code ]]; then
        echo -e "  ${GREEN}✓${NC} $message (exit code: $actual_code)"
        ((PASS_COUNT++))
        return 0
    else
        echo -e "  ${RED}✗${NC} $message"
        echo -e "    Expected exit code: $expected_code"
        echo -e "    Actual exit code:   $actual_code"
        echo -e "    Command: $command"
        ((FAIL_COUNT++))
        return 1
    fi
}

assert_output_contains() {
    local expected="$1"
    local command="$2"
    local message="${3:-}"

    ((TEST_COUNT++))

    local output
    output=$(eval "$command" 2>&1)

    if echo "$output" | grep -q -e "$expected"; then
        echo -e "  ${GREEN}✓${NC} $message"
        ((PASS_COUNT++))
        return 0
    else
        echo -e "  ${RED}✗${NC} $message"
        echo -e "    Expected to find: '$expected'"
        echo -e "    Output: $output"
        ((FAIL_COUNT++))
        return 1
    fi
}

assert_output_not_contains() {
    local unexpected="$1"
    local command="$2"
    local message="${3:-}"

    ((TEST_COUNT++))

    local output
    output=$(eval "$command" 2>&1)

    if ! echo "$output" | grep -q -e "$unexpected"; then
        echo -e "  ${GREEN}✓${NC} $message"
        ((PASS_COUNT++))
        return 0
    else
        echo -e "  ${RED}✗${NC} $message"
        echo -e "    Should not find: '$unexpected'"
        echo -e "    Output: $output"
        ((FAIL_COUNT++))
        return 1
    fi
}

# Skip test
skip_test() {
    local message="$1"
    ((TEST_COUNT++))
    ((SKIP_COUNT++))
    echo -e "  ${YELLOW}⏭${NC} $message (skipped)"
}

# Mock restic command
mock_restic() {
    cat > "$TEST_TEMP_DIR/mock_restic" << 'EOF'
#!/usr/bin/env bash
echo "mock_restic called with: $*"
# Simulate successful restic command
exit 0
EOF
    chmod +x "$TEST_TEMP_DIR/mock_restic"
    export PATH="$TEST_TEMP_DIR:$PATH"
}

# Create test environment files
create_test_env_file() {
    cat > "$TEST_TEMP_DIR/etc/restic/restic.env" << EOF
RESTIC_REPOSITORY=$TEST_TEMP_DIR/mnt/backup/restic-home
RESTIC_PASSWORD_FILE=$TEST_TEMP_DIR/etc/restic/home.pass
RESTIC_CACHE_DIR=$TEST_TEMP_DIR/var/cache/restic
EOF

    # Create password file
    echo "test-password-123" > "$TEST_TEMP_DIR/etc/restic/home.pass"
    chmod 600 "$TEST_TEMP_DIR/etc/restic/home.pass"
    chmod 600 "$TEST_TEMP_DIR/etc/restic/restic.env"
}

# Setup mount point
setup_mount_point() {
    local mounted="${1:-true}"

    if [[ "$mounted" == "true" ]]; then
        # Create a fake mount
        touch "$TEST_TEMP_DIR/mnt/backup/.mounted"
        echo -e "${BLUE}Mount point setup (mounted)${NC}"
    else
        # Ensure no mount
        rm -f "$TEST_TEMP_DIR/mnt/backup/.mounted"
        echo -e "${BLUE}Mount point setup (unmounted)${NC}"
    fi
}

# Run a test
run_test() {
    local test_name="$1"
    local test_function="$2"

    echo -e "\n${BLUE}Running test: $test_name${NC}"

    # Save current state
    local original_test_count=$TEST_COUNT
    local original_pass_count=$PASS_COUNT
    local original_fail_count=$FAIL_COUNT

    # Run test
    if $test_function; then
        local new_tests=$((TEST_COUNT - original_test_count))
        local new_passes=$((PASS_COUNT - original_pass_count))
        local new_fails=$((FAIL_COUNT - original_fail_count))

        if [[ $new_fails -eq 0 ]]; then
            echo -e "${GREEN}Test passed: $test_name${NC}"
        else
            echo -e "${RED}Test failed: $test_name${NC}"
        fi
    else
        echo -e "${RED}Test error: $test_name${NC}"
    fi
}