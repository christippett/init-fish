#!/bin/bash

# Test script for fish shell installation
# This script tests both the basic fish installation and the extras installation

set -e  # Exit on error

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Test result tracking
TESTS_PASSED=0
TESTS_FAILED=0

print_header() {
    echo -e "\n${BLUE}========================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}========================================${NC}\n"
}

print_test() {
    echo -e "${YELLOW}TEST:${NC} $1"
}

print_pass() {
    echo -e "${GREEN}✓ PASS:${NC} $1"
    ((TESTS_PASSED++))
}

print_fail() {
    echo -e "${RED}✗ FAIL:${NC} $1"
    ((TESTS_FAILED++))
}

run_test() {
    local test_name="$1"
    local test_command="$2"

    print_test "$test_name"
    if eval "$test_command" > /dev/null 2>&1; then
        print_pass "$test_name"
        return 0
    else
        print_fail "$test_name"
        return 1
    fi
}

# ==============================================================================
# Phase 1: Test Fish Shell Installation
# ==============================================================================

print_header "Phase 1: Installing Fish Shell"

echo "Running installer with -y flag (non-interactive)..."
if bash install.sh -y; then
    print_pass "Fish installer completed successfully"
else
    print_fail "Fish installer failed"
    exit 1
fi

print_header "Phase 1: Verifying Fish Installation"

# Test 1: Check if fish binary exists and is executable
run_test "Fish binary is installed" "command -v fish"

# Test 2: Check if fish --version works
run_test "Fish version command works" "fish --version"

# Test 3: Check if fish config directory exists
run_test "Fish config directory exists" "test -d \$HOME/.config/fish"

# Test 4: Check if fish config file exists
run_test "Fish config file exists" "test -f \$HOME/.config/fish/config.fish"

# Test 5: Check if fish is added to /etc/shells
FISH_PATH=$(command -v fish)
run_test "Fish is added to /etc/shells" "grep -q '$FISH_PATH' /etc/shells"

# Test 6: Verify fish shell can be launched
run_test "Fish shell launches successfully" "fish -c 'echo test'"

# ==============================================================================
# Phase 2: Test Extras Installation
# ==============================================================================

print_header "Phase 2: Installing Extras (Fisher, Tide, fzf)"

echo "Running installer (option 2: Install Extras - interactive)..."
# Note: Using 'c' to continue with default selections in extras menu
# The -y flag does not support extras installation (interactive only)
if printf "2\nc\n" | bash install.sh; then
    print_pass "Extras installer completed successfully"
else
    print_fail "Extras installer failed"
    exit 1
fi

print_header "Phase 2: Verifying Extras Installation"

# Test 7: Check if Fisher is installed
run_test "Fisher plugin manager is installed" "fish -c 'type -q fisher'"

# Test 8: Check if Tide is installed
run_test "Tide prompt is installed" "fish -c 'type -q tide'"

# Test 9: Check if fzf binary is installed
run_test "fzf binary is installed" "command -v fzf"

# Test 10: Check if fzf fish plugin is installed
# Note: The fzf.fish plugin provides various fzf key bindings
# We check if the plugin is available by checking for fzf_key_bindings or similar
if fish -c "functions -q fzf_key_bindings" || fish -c "functions -q fzf_configure_bindings"; then
    print_pass "fzf fish plugin is installed"
    ((TESTS_PASSED++))
else
    print_fail "fzf fish plugin is installed"
    ((TESTS_FAILED++))
fi

# ==============================================================================
# Test Summary
# ==============================================================================

print_header "Test Summary"

TOTAL_TESTS=$((TESTS_PASSED + TESTS_FAILED))
echo -e "Total Tests: ${BLUE}$TOTAL_TESTS${NC}"
echo -e "Passed: ${GREEN}$TESTS_PASSED${NC}"
echo -e "Failed: ${RED}$TESTS_FAILED${NC}"

if [ $TESTS_FAILED -eq 0 ]; then
    echo -e "\n${GREEN}========================================${NC}"
    echo -e "${GREEN}All tests passed! ✓${NC}"
    echo -e "${GREEN}========================================${NC}\n"
    exit 0
else
    echo -e "\n${RED}========================================${NC}"
    echo -e "${RED}Some tests failed! ✗${NC}"
    echo -e "${RED}========================================${NC}\n"
    exit 1
fi
