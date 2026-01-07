#!/usr/bin/env bash
# Test runner for vaultrest backup system

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Load test library
source "$SCRIPT_DIR/helpers/test_lib.sh"

# Test suites to run
TEST_SUITES=()

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --unit)
            TEST_SUITES+=("unit")
            shift
            ;;
        --integration)
            TEST_SUITES+=("integration")
            shift
            ;;
        --all)
            TEST_SUITES=("unit" "integration")
            shift
            ;;
        --help)
            echo "Usage: $0 [OPTIONS]"
            echo "Options:"
            echo "  --unit        Run unit tests only"
            echo "  --integration Run integration tests only"
            echo "  --all         Run all tests (default)"
            echo "  --help        Show this help message"
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            echo "Use --help for usage information"
            exit 1
            ;;
    esac
done

# Default to all tests if none specified
if [[ ${#TEST_SUITES[@]} -eq 0 ]]; then
    TEST_SUITES=("unit" "integration")
fi

# Function to run unit tests
run_unit_tests() {
    start_test_suite "Unit Tests"

    # Find all unit test files
    local test_files=()
    while IFS= read -r -d '' file; do
        test_files+=("$file")
    done < <(find "$SCRIPT_DIR/unit" -name "*.sh" -type f -print0)

    if [[ ${#test_files[@]} -eq 0 ]]; then
        echo "No unit tests found"
        return 0
    fi

    # Run each test file
    for test_file in "${test_files[@]}"; do
        echo -e "\n${BLUE}Running unit test: $(basename "$test_file")${NC}"
        source "$test_file"
    done

    end_test_suite
}

# Function to run integration tests
run_integration_tests() {
    start_test_suite "Integration Tests"

    # Find all integration test files
    local test_files=()
    while IFS= read -r -d '' file; do
        test_files+=("$file")
    done < <(find "$SCRIPT_DIR/integration" -name "*.sh" -type f -print0)

    if [[ ${#test_files[@]} -eq 0 ]]; then
        echo "No integration tests found"
        return 0
    fi

    # Run each test file
    for test_file in "${test_files[@]}"; do
        echo -e "\n${BLUE}Running integration test: $(basename "$test_file")${NC}"
        source "$test_file"
    done

    end_test_suite
}

# Main test execution
main() {
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}    vaultrest Backup System Tests      ${NC}"
    echo -e "${BLUE}========================================${NC}"

    # Initialize test environment
    init_test_env

    # Run selected test suites
    local overall_result=0

    for suite in "${TEST_SUITES[@]}"; do
        case $suite in
            unit)
                if ! run_unit_tests; then
                    overall_result=1
                fi
                ;;
            integration)
                if ! run_integration_tests; then
                    overall_result=1
                fi
                ;;
        esac
    done

    # Cleanup
    cleanup_test_env

    echo -e "\n${BLUE}========================================${NC}"
    if [[ $overall_result -eq 0 ]]; then
        echo -e "${GREEN}All tests completed successfully!${NC}"
    else
        echo -e "${RED}Some tests failed!${NC}"
    fi
    echo -e "${BLUE}========================================${NC}"

    exit $overall_result
}

# Trap signals for cleanup
trap 'cleanup_test_env; exit 1' INT TERM EXIT

# Run main function
main